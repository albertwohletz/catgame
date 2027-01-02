from __future__ import annotations

import json
import os
from pathlib import Path
from typing import Tuple

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

# Configure test settings BEFORE importing app modules
os.environ["DATABASE_URL"] = "sqlite+pysqlite:///:memory:"
os.environ["ADMIN_USERNAME"] = "testadmin"
os.environ["ADMIN_PASSWORD"] = "supersecret"
os.environ["RATE_LIMIT_ENABLED"] = "false"

from app import db as app_db  # noqa: E402
from app.auth import rate_limiter  # noqa: E402
from app.config import get_settings  # noqa: E402
from app.main import create_app  # noqa: E402


@pytest.fixture()
def client() -> TestClient:
    get_settings.cache_clear()
    rate_limiter.reset()

    test_engine = create_engine(
        "sqlite+pysqlite:///:memory:",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
        future=True,
    )
    TestingSessionLocal = sessionmaker(
        bind=test_engine, autoflush=False, autocommit=False, expire_on_commit=False
    )
    app_db.Base.metadata.create_all(bind=test_engine)

    # Patch SessionLocal used by /health as well as FastAPI get_db dependency
    app_db.engine = test_engine
    app_db.SessionLocal = TestingSessionLocal

    import app.main as main_mod

    main_mod.SessionLocal = TestingSessionLocal

    def _override_get_db():
        db = TestingSessionLocal()
        try:
            yield db
        finally:
            db.close()

    app = create_app()
    app.dependency_overrides[app_db.get_db] = _override_get_db
    with TestClient(app) as tc:
        yield tc

    app_db.Base.metadata.drop_all(bind=test_engine)


def _register(client: TestClient, display_name: str = "", cat_name: str = "") -> dict:
    r = client.post(
        "/v1/players/register",
        json={"display_name": display_name, "cat_name": cat_name, "platform": "web_desktop"},
    )
    assert r.status_code == 201, r.text
    return r.json()


def _admin_auth() -> Tuple[str, str]:
    return ("testadmin", "supersecret")


def test_health(client: TestClient) -> None:
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}


def test_player_registration_update_and_multi_device_recovery(client: TestClient) -> None:
    # Device A registers and sets names
    p_a = _register(client, display_name="Alice", cat_name="Mochi")
    assert p_a["recovery_code"].startswith("CAT-")
    assert len(p_a["recovery_code"]) == 18

    me = client.get("/v1/players/me", headers={"X-Player-Token": p_a["token"]})
    assert me.status_code == 200
    assert me.json()["display_name"] == "Alice"
    assert me.json()["cat_name"] == "Mochi"

    # Update name via PATCH
    upd = client.patch(
        "/v1/players/me",
        headers={"X-Player-Token": p_a["token"]},
        json={"display_name": "AliceCat"},
    )
    assert upd.status_code == 200
    assert upd.json()["display_name"] == "AliceCat"
    assert upd.json()["cat_name"] == "Mochi"

    # Device B starts anonymous, plays 1 run, then pastes Alice's recovery code (lowercase + no dashes!)
    p_b = _register(client)
    run_b = client.post(
        "/v1/runs",
        headers={"X-Player-Token": p_b["token"]},
        json={"scenario_id": 0, "shop_cats": ["chef_cat", "party_cat"]},
    )
    assert run_b.status_code == 201

    raw_code = p_a["recovery_code"].lower().replace("-", "")
    rec = client.post(
        "/v1/players/recover",
        json={"recovery_code": raw_code, "platform": "web_mobile", "merge_current_token": p_b["token"]},
    )
    assert rec.status_code == 200, rec.text
    rec_data = rec.json()
    assert rec_data["player_id"] == p_a["player_id"]
    assert rec_data["display_name"] == "AliceCat"
    assert rec_data["cat_name"] == "Mochi"
    assert rec_data["merged_runs"] == 1
    assert rec_data["token"] != p_a["token"]

    # Both Device A and Device B tokens remain valid simultaneously!
    assert client.get("/v1/players/me", headers={"X-Player-Token": p_a["token"]}).status_code == 200
    assert client.get("/v1/players/me", headers={"X-Player-Token": rec_data["token"]}).status_code == 200

    # Bad recovery code returns 400 / 404
    assert client.post("/v1/players/recover", json={"recovery_code": "INVALID"}).status_code == 400
    assert client.post("/v1/players/recover", json={"recovery_code": "CAT-2222-3333-4444"}).status_code == 404


def test_player_stats_endpoint_streaks_catalogue_and_device_sync(client: TestClient) -> None:
    # Unauthenticated request rejected
    assert client.get("/v1/players/me/stats").status_code == 401

    p1 = _register(client, display_name="StatCat", cat_name="Mochi")
    h1 = {"X-Player-Token": p1["token"]}

    # Fresh player returns empty zeros for all 12 scenarios + empty won_cats
    empty = client.get("/v1/players/me/stats", headers=h1)
    assert empty.status_code == 200, empty.text
    ed = empty.json()
    assert ed["display_name"] == "StatCat"
    assert ed["cat_name"] == "Mochi"
    assert ed["scenarios"]["0"] == {
        "wins": 0,
        "losses": 0,
        "current_streak": 0,
        "best_streak": 0,
        "fast_streak": 0,
        "best_fast_streak": 0,
        "fastest_clear": -1,
    }
    assert ed["won_cats"] == {}
    assert ed["earned_badges"] == {}

    def _finish(
        scenario_id: int,
        status: str,
        days_played: int,
        deck: list[str] | None = None,
        badges: list[str] | None = None,
    ) -> str:
        r = client.post("/v1/runs", headers=h1, json={"scenario_id": scenario_id})
        assert r.status_code == 201
        rid = r.json()["run_id"]
        f = client.post(
            f"/v1/runs/{rid}/finish",
            headers=h1,
            json={
                "status": status,
                "days_played": days_played,
                "winning_stars": 4 if status == "won" else 0,
                "final_deck": deck or [],
                "badges_earned": badges or [],
            },
        )
        assert f.status_code == 200, f.text
        return rid

    # Scenario 0: W(18), W(15), L(25), W(20), restarted(5) -> 3W/1L, current_streak=1, best_streak=2, fast_streak=1, best_fast_streak=2, fastest=15
    _finish(0, "won", 18, ["Chill Cat", "Chill Cat", "Fortune Cat"], ["untouchable", "untouchable", "scaredy_cat"])
    _finish(0, "won", 15, ["Chill Cat", "Party Cat"], ["speedrunner", "untouchable"])
    _finish(0, "lost", 25, ["Chill Cat"], ["so_close", "bust_magnet"])
    _finish(0, "won", 20, ["Fortune Cat", "Party Cat"], ["bustin_feel_good"])
    _finish(0, "restarted", 5, ["Chill Cat"], ["jenga_master"])
    # Scenario 1: W(19), W(22), W(18) -> 3-win streak, but slow win breaks fast_streak so best_fast_streak stays 1
    _finish(1, "won", 19, ["Chill Cat"], ["scaredy_cat"])
    _finish(1, "won", 22, ["Chill Cat"])
    _finish(1, "won", 18, ["Chill Cat"])
    # Hidden win should be excluded from player stats
    hidden_id = _finish(3, "won", 12, ["Pirate Cat"], ["mew_miracle"])
    client.post(f"/admin/api/runs/{hidden_id}/hide", auth=_admin_auth(), json={"hidden": True})

    st_res = client.get("/v1/players/me/stats", headers=h1)
    assert st_res.status_code == 200, st_res.text
    st = st_res.json()
    assert st["scenarios"]["0"] == {
        "wins": 3,
        "losses": 1,
        "current_streak": 1,
        "best_streak": 2,
        "fast_streak": 1,
        "best_fast_streak": 2,
        "fastest_clear": 15,
    }
    assert st["scenarios"]["1"] == {
        "wins": 3,
        "losses": 0,
        "current_streak": 3,
        "best_streak": 3,
        "fast_streak": 1,
        "best_fast_streak": 1,
        "fastest_clear": 18,
    }
    assert st["scenarios"]["3"]["wins"] == 0
    # Duplicate Chill Cat in a single run counts once per win (5 wins total across scenarios 0 & 1)
    assert st["won_cats"] == {"Chill Cat": 5, "Fortune Cat": 2, "Party Cat": 2}
    # Earned badges aggregate across wins & losses, deduplicate within a run, and exclude restarted/hidden runs
    assert st["earned_badges"] == {
        "bust_magnet": 1,
        "bustin_feel_good": 1,
        "scaredy_cat": 2,
        "so_close": 1,
        "speedrunner": 1,
        "untouchable": 2,
    }

    # Linking a second device gives it the exact same DB stats
    rec = client.post("/v1/players/recover", json={"recovery_code": p1["recovery_code"], "platform": "web_mobile"})
    assert rec.status_code == 200
    st2 = client.get("/v1/players/me/stats", headers={"X-Player-Token": rec.json()["token"]}).json()
    assert st2["scenarios"]["0"] == st["scenarios"]["0"]
    assert st2["won_cats"] == st["won_cats"]
    assert st2["earned_badges"] == st["earned_badges"]


def test_run_lifecycle_flush_idempotency_beacon_and_validation(client: TestClient) -> None:
    p1 = _register(client, display_name="PlayerOne")
    p2 = _register(client, display_name="PlayerTwo")
    h1 = {"X-Player-Token": p1["token"]}
    h2 = {"X-Player-Token": p2["token"]}

    # Custom scenario requires a valid scenario_code
    bad_custom = client.post("/v1/runs", headers=h1, json={"scenario_id": 6, "scenario_code": ""})
    assert bad_custom.status_code == 422

    # Start preset scenario 0 run
    r_start = client.post(
        "/v1/runs",
        headers=h1,
        json={"scenario_id": 0, "shop_cats": ["fortune_cat", "quiet_cat", "party_cat"], "platform": "web_desktop"},
    )
    assert r_start.status_code == 201
    run_id = r_start.json()["run_id"]
    assert r_start.json()["leaderboard_key"] == "preset:0"

    # Flush Day 1 events & day summary
    day1_payload = {
        "days": [
            {
                "day_num": 1,
                "starting_pop": 0,
                "starting_cash": 0,
                "starting_tower_size": 5,
                "starting_deck_size": 9,
                "pop_earned": 7,
                "cash_earned": 2,
                "busted": False,
                "stars_in_house": 0,
                "cats_admitted": 4,
                "final_noise": 1,
                "cats_bought": ["Fortune Cat"],
                "tower_upgrades": 1,
            }
        ],
        "events": [
            {
                "seq": 1,
                "day_num": 1,
                "phase": "house",
                "action_type": "open_door",
                "elapsed_ms": 1200,
                "payload": {"cat": "Chill Cat", "noise_before": 0, "noise_after": 0, "cats_inside": 1, "tower_size": 5},
            },
            {
                "seq": 2,
                "day_num": 1,
                "phase": "shop",
                "action_type": "buy_cat",
                "elapsed_ms": 9500,
                "payload": {"cat": "Fortune Cat", "cost": 3, "pop_after": 4},
            },
        ],
    }
    f1 = client.post(f"/v1/runs/{run_id}/flush", headers=h1, json=day1_payload)
    assert f1.status_code == 200
    assert f1.json()["events_inserted"] == 2
    assert f1.json()["days_upserted"] == 1

    # Retrying the same flush is idempotent (0 duplicate events inserted)
    f1_retry = client.post(f"/v1/runs/{run_id}/flush", headers=h1, json=day1_payload)
    assert f1_retry.status_code == 200
    assert f1_retry.json()["events_inserted"] == 0

    # Another player cannot flush or finish this run
    assert client.post(f"/v1/runs/{run_id}/flush", headers=h2, json=day1_payload).status_code == 403

    # Beacon endpoint works with Content-Type: text/plain and token in body
    beacon_body = json.dumps(
        {
            "token": p1["token"],
            "events": [
                {
                    "seq": 3,
                    "day_num": 2,
                    "phase": "house",
                    "action_type": "use_ability",
                    "elapsed_ms": 14000,
                    "payload": {"source_cat": "Police Cat", "ability": "BOOT", "target_cat": "Fat Cat"},
                }
            ],
            "days": [],
        }
    )
    b_res = client.post(
        f"/v1/runs/{run_id}/beacon",
        content=beacon_body,
        headers={"Content-Type": "text/plain"},
    )
    assert b_res.status_code == 200, b_res.text
    assert b_res.json()["events_inserted"] == 1

    # Win validation rejects < 4 stars
    bad_win = client.post(
        f"/v1/runs/{run_id}/finish",
        headers=h1,
        json={"status": "won", "days_played": 15, "winning_stars": 3},
    )
    assert bad_win.status_code == 422

    # Valid win computes days_left = 25 - 15 = 10 server-side
    good_win = client.post(
        f"/v1/runs/{run_id}/finish",
        headers=h1,
        json={
            "status": "won",
            "days_played": 15,
            "days_failed": 1,
            "final_tower_size": 8,
            "final_deck": ["Chill Cat", "Fortune Cat", "Party Cat"],
            "total_popularity": 120,
            "total_cash": 40,
            "best_pop_day": 22,
            "best_cash_day": 9,
            "time_seconds": 310,
            "winning_stars": 4,
            "days": [
                {
                    "day_num": 15,
                    "pop_earned": 20,
                    "cash_earned": 5,
                    "won": True,
                    "stars_in_house": 4,
                    "cats_admitted": 7,
                    "final_noise": 2,
                }
            ],
        },
    )
    assert good_win.status_code == 200, good_win.text
    assert good_win.json()["days_left"] == 10
    assert good_win.json()["status"] == "won"

    # Late abandon call cannot downgrade an already-won run
    late_abandon = client.post(
        f"/v1/runs/{run_id}/finish",
        headers=h1,
        json={"status": "abandoned", "days_played": 15},
    )
    assert late_abandon.status_code == 200
    assert late_abandon.json()["status"] == "won"
    assert late_abandon.json()["days_left"] == 10


def test_preset_and_custom_leaderboards_dedup_and_retroactive_naming(client: TestClient) -> None:
    p1 = _register(client, display_name="SpeedCat")
    p2 = _register(client, display_name="CozyCat")
    p_anon = _register(client, display_name="")  # Wins before setting name

    def _win_run(token: str, scenario_id: int, days_played: int, time_seconds: int, code: str = "") -> str:
        hdrs = {"X-Player-Token": token}
        s = client.post("/v1/runs", headers=hdrs, json={"scenario_id": scenario_id, "scenario_code": code})
        assert s.status_code == 201, s.text
        rid = s.json()["run_id"]
        f = client.post(
            f"/v1/runs/{rid}/finish",
            headers=hdrs,
            json={
                "status": "won",
                "days_played": days_played,
                "time_seconds": time_seconds,
                "winning_stars": 4,
            },
        )
        assert f.status_code == 200, f.text
        return rid

    # p1 wins scenario 0 twice: Day 16 (9 left, 400s) and Day 14 (11 left, 320s) -> only best (11 left) listed!
    _win_run(p1["token"], 0, 16, 400)
    _win_run(p1["token"], 0, 14, 320)
    # p2 also wins Day 14 (11 left) but faster (250s) -> ranks #1 via time tie-breaker!
    _win_run(p2["token"], 0, 14, 250)
    # p_anon wins Day 12 (13 left) with no name yet -> hidden until named
    _win_run(p_anon["token"], 0, 12, 500)

    lb = client.get("/v1/leaderboards/preset/0")
    assert lb.status_code == 200
    scores = lb.json()["scores"]
    assert len(scores) == 2
    assert scores[0]["player_name"] == "CozyCat"
    assert scores[0]["days_left"] == 11
    assert scores[0]["time_seconds"] == 250
    assert scores[1]["player_name"] == "SpeedCat"
    assert scores[1]["days_left"] == 11

    # Once p_anon sets a leaderboard name, their winning run immediately claims #1!
    client.patch("/v1/players/me", headers={"X-Player-Token": p_anon["token"]}, json={"display_name": "LateNamer"})
    lb_after = client.get("/v1/leaderboards/preset/0").json()["scores"]
    assert len(lb_after) == 3
    assert lb_after[0]["player_name"] == "LateNamer"
    assert lb_after[0]["days_left"] == 13

    # Custom scenario shared code leaderboard (friends using 6CFU-GB4HT vs 6cfugb4ht)
    _win_run(p1["token"], 6, 18, 300, code="6CFU-GB4HT")
    _win_run(p2["token"], 6, 15, 290, code="6cfugb4ht")
    clb = client.get("/v1/leaderboards/custom/6cfugb4ht")
    assert clb.status_code == 200
    assert clb.json()["scenario_code"] == "6CFU-GB4HT"
    cscores = clb.json()["scores"]
    assert len(cscores) == 2
    assert cscores[0]["player_name"] == "CozyCat"
    assert cscores[0]["days_left"] == 10
    assert cscores[1]["player_name"] == "SpeedCat"
    assert cscores[1]["days_left"] == 7


def test_preset_and_custom_streak_leaderboards(client: TestClient) -> None:
    p_alice = _register(client, display_name="Alice")
    p_bob = _register(client, display_name="Bob")
    p_loss = _register(client, display_name="LossOnly")
    p_anon = _register(client, display_name="")

    def _finish(token: str, scenario_id: int, status: str, days_played: int = 18, code: str = "") -> str:
        hdrs = {"X-Player-Token": token}
        s = client.post("/v1/runs", headers=hdrs, json={"scenario_id": scenario_id, "scenario_code": code})
        assert s.status_code == 201, s.text
        rid = s.json()["run_id"]
        f = client.post(
            f"/v1/runs/{rid}/finish",
            headers=hdrs,
            json={
                "status": status,
                "days_played": days_played,
                "winning_stars": 4 if status == "won" else 0,
            },
        )
        assert f.status_code == 200, f.text
        return rid

    # Alice on Scenario 0: W, W, restarted (ignored), W, L, W -> best_streak=3, current_streak=1, wins=4
    _finish(p_alice["token"], 0, "won", 20)
    _finish(p_alice["token"], 0, "won", 19)
    _finish(p_alice["token"], 0, "restarted", 4)
    _finish(p_alice["token"], 0, "won", 18)
    _finish(p_alice["token"], 0, "lost", 25)
    _finish(p_alice["token"], 0, "won", 21)

    # Bob on Scenario 0: W, L, W, W -> best_streak=2, current_streak=2, wins=3
    # Plus a hidden win that must NOT extend his streak to 3!
    _finish(p_bob["token"], 0, "won", 17)
    _finish(p_bob["token"], 0, "lost", 25)
    _finish(p_bob["token"], 0, "won", 16)
    _finish(p_bob["token"], 0, "won", 15)
    hidden_win = _finish(p_bob["token"], 0, "won", 14)
    client.post(f"/admin/api/runs/{hidden_win}/hide", auth=_admin_auth(), json={"hidden": True})

    # LossOnly loses twice -> excluded from streaks
    _finish(p_loss["token"], 0, "lost", 25)
    _finish(p_loss["token"], 0, "lost", 25)

    # Anonymous player gets a 4-win streak -> hidden until named
    for _ in range(4):
        _finish(p_anon["token"], 0, "won", 20)

    lb = client.get("/v1/leaderboards/preset/0")
    assert lb.status_code == 200, lb.text
    streaks = lb.json()["streaks"]
    assert len(streaks) == 2
    assert streaks[0]["rank"] == 1
    assert streaks[0]["player_name"] == "Alice"
    assert streaks[0]["best_streak"] == 3
    assert streaks[0]["current_streak"] == 1
    assert streaks[0]["wins"] == 4
    assert streaks[0]["timestamp"] > 0

    assert streaks[1]["rank"] == 2
    assert streaks[1]["player_name"] == "Bob"
    assert streaks[1]["best_streak"] == 2
    assert streaks[1]["current_streak"] == 2
    assert streaks[1]["wins"] == 3

    # Naming the anonymous player immediately puts them at #1 with a 4-win streak
    client.patch("/v1/players/me", headers={"X-Player-Token": p_anon["token"]}, json={"display_name": "StreakKing"})
    streaks_after = client.get("/v1/leaderboards/preset/0").json()["streaks"]
    assert [s["player_name"] for s in streaks_after] == ["StreakKing", "Alice", "Bob"]
    assert streaks_after[0]["best_streak"] == 4

    # Custom scenario streak leaderboard works per scenario code
    _finish(p_bob["token"], 6, "won", 19, code="6CFU-GB4HT")
    _finish(p_bob["token"], 6, "won", 18, code="6cfugb4ht")
    _finish(p_alice["token"], 6, "won", 15, code="6CFU-GB4HT")
    clb = client.get("/v1/leaderboards/custom/6cfugb4ht")
    assert clb.status_code == 200, clb.text
    cstreaks = clb.json()["streaks"]
    assert len(cstreaks) == 2
    assert cstreaks[0]["player_name"] == "Bob"
    assert cstreaks[0]["best_streak"] == 2
    assert cstreaks[1]["player_name"] == "Alice"
    assert cstreaks[1]["best_streak"] == 1


def test_admin_analytics_dashboard_and_moderation(client: TestClient) -> None:
    # Unauthenticated admin requests are rejected
    assert client.get("/admin").status_code == 401
    assert client.get("/admin/api/overview", auth=("testadmin", "wrong")).status_code == 401

    # Seed one win and one loss on Scenario 0
    p1 = _register(client, display_name="Analyst")
    h1 = {"X-Player-Token": p1["token"]}

    win_id = client.post("/v1/runs", headers=h1, json={"scenario_id": 0, "shop_cats": ["fortune_cat", "party_cat"]}).json()["run_id"]
    client.post(
        f"/v1/runs/{win_id}/finish",
        headers=h1,
        json={
            "status": "won",
            "days_played": 16,
            "time_seconds": 210,
            "winning_stars": 4,
            "final_deck": ["Chill Cat", "Fortune Cat", "Party Cat"],
            "days": [
                {
                    "day_num": 1,
                    "pop_earned": 8,
                    "cash_earned": 3,
                    "busted": False,
                    "cats_bought": ["Fortune Cat"],
                    "tower_upgrades": 1,
                }
            ],
            "events": [
                {
                    "seq": 1,
                    "day_num": 1,
                    "phase": "house",
                    "action_type": "open_door",
                    "payload": {"cat": "Bongo Cat", "noise_before": 1, "noise_after": 2, "cats_inside": 3, "tower_size": 5},
                },
                {
                    "seq": 2,
                    "day_num": 1,
                    "phase": "house",
                    "action_type": "use_ability",
                    "payload": {"source_cat": "Police Cat", "ability": "BOOT", "target_cat": "Bongo Cat"},
                },
                {
                    "seq": 3,
                    "day_num": 1,
                    "phase": "shop",
                    "action_type": "undo_purchase",
                    "payload": {"undone_type": "cat", "label": "Chef Cat", "refund": 3},
                },
            ],
        },
    )

    loss_id = client.post("/v1/runs", headers=h1, json={"scenario_id": 0, "shop_cats": ["chef_cat", "party_cat"]}).json()["run_id"]
    client.post(
        f"/v1/runs/{loss_id}/finish",
        headers=h1,
        json={
            "status": "lost",
            "days_played": 25,
            "days_failed": 4,
            "days": [
                {
                    "day_num": 2,
                    "busted": True,
                    "bust_reason": "noise",
                    "iou_type": "cash",
                    "iou_penalty": 7,
                    "cats_bought": ["Chef Cat"],
                }
            ],
            "events": [
                {
                    "seq": 1,
                    "day_num": 2,
                    "phase": "house",
                    "action_type": "open_door",
                    "payload": {"cat": "Bongo Cat", "noise_before": 2, "noise_after": 3, "cats_inside": 4, "tower_size": 5},
                }
            ],
        },
    )

    # HTML dashboard renders
    html_res = client.get("/admin", auth=_admin_auth())
    assert html_res.status_code == 200
    assert "CatGame Balance" in html_res.text

    # Overview
    ov = client.get("/admin/api/overview", auth=_admin_auth()).json()
    assert ov["total_players"] == 1
    assert ov["total_runs"] == 2
    assert ov["completed_win_rate"] == 50.0
    assert ov["total_events"] == 4

    # Scenarios
    sc = client.get("/admin/api/scenarios", auth=_admin_auth()).json()
    s0 = next(x for x in sc["scenarios"] if x["scenario_id"] == 0)
    assert s0["won"] == 1
    assert s0["lost"] == 1
    assert s0["completed_win_rate"] == 50.0
    assert s0["avg_clear_day"] == 16.0

    # Cats impact
    cats = client.get("/admin/api/cats?scenario_id=0", auth=_admin_auth()).json()
    assert cats["baseline_win_rate"] == 50.0
    fc = next(x for x in cats["cats"] if x["cat"] == "Fortune Cat")
    assert fc["win_rate_when_bought"] == 100.0
    assert fc["win_rate_delta"] == 50.0
    cc = next(x for x in cats["cats"] if x["cat"] == "Chef Cat")
    assert cc["win_rate_when_bought"] == 0.0
    assert cc["undo_count"] == 1

    # Push-luck risk matrix & abilities
    pl = client.get("/admin/api/push-luck?scenario_id=0", auth=_admin_auth()).json()
    assert any(cell["noise_before"] == 2 and cell["bust_rate"] == 100.0 for cell in pl["risk_matrix"])
    ab = client.get("/admin/api/abilities?scenario_id=0", auth=_admin_auth()).json()
    assert ab["abilities"][0]["source_cat"] == "Police Cat"
    assert ab["abilities"][0]["top_targets"][0]["cat"] == "Bongo Cat"

    # Players & recovery code admin lookup (human-queryable by name/cat/code, admin-only)
    assert client.get("/admin/api/players").status_code == 401
    pl_all = client.get("/admin/api/players", auth=_admin_auth()).json()
    assert len(pl_all["players"]) == 1
    assert pl_all["players"][0]["display_name"] == "Analyst"
    assert pl_all["players"][0]["recovery_code"] == p1["recovery_code"]
    pl_search = client.get(f"/admin/api/players?q={p1['recovery_code'][:8]}", auth=_admin_auth()).json()
    assert len(pl_search["players"]) == 1
    assert client.get("/admin/api/players?q=nomatch", auth=_admin_auth()).json()["players"] == []

    # Run detail timeline
    detail = client.get(f"/admin/api/runs/{win_id}", auth=_admin_auth()).json()
    assert len(detail["events"]) == 3
    assert len(detail["days"]) == 1
    assert detail["run"]["recovery_code"] == p1["recovery_code"]

    # Moderation: hiding winning run removes it from leaderboard & overview
    hide_res = client.post(f"/admin/api/runs/{win_id}/hide", auth=_admin_auth(), json={"hidden": True})
    assert hide_res.status_code == 200
    assert hide_res.json()["hidden"] is True
    assert client.get("/v1/leaderboards/preset/0").json()["scores"] == []
    assert client.get("/admin/api/overview", auth=_admin_auth()).json()["total_runs"] == 1


def test_admin_scenario_filtering_unbought_cats_and_player_journeys(client: TestClient) -> None:
    alice = _register(client, display_name="Alice")
    bob = _register(client, display_name="Bob")
    cara = _register(client, display_name="Cara")
    ha = {"X-Player-Token": alice["token"]}
    hb = {"X-Player-Token": bob["token"]}
    hc = {"X-Player-Token": cara["token"]}

    shop_s3 = ["Fortune Cat", "Greedy Cat", "Quiet Cat", "Laser Cat"]

    def _run(
        headers: dict,
        scenario_id: int,
        status: str,
        days_played: int,
        days: list,
        shop_cats: list,
        scenario_code: str = "",
        final_tower_size: int = 6,
        final_deck: list | None = None,
        events: list | None = None,
    ) -> str:
        r = client.post(
            "/v1/runs",
            headers=headers,
            json={"scenario_id": scenario_id, "scenario_code": scenario_code, "shop_cats": shop_cats},
        )
        assert r.status_code == 201, r.text
        rid = r.json()["run_id"]
        fin = client.post(
            f"/v1/runs/{rid}/finish",
            headers=headers,
            json={
                "status": status,
                "days_played": days_played,
                "final_tower_size": final_tower_size,
                "final_deck": final_deck or [],
                "time_seconds": 180,
                "winning_stars": 4 if status == "won" else 0,
                "days": days,
                "events": events or [],
            },
        )
        assert fin.status_code == 200, fin.text
        return rid

    # Alice on Scenario 3 (Cat Heist): Try #1 restarted, Try #2 lost, Try #3 FIRST WIN (pivots to Quiet Cat, drops Greedy Cat), Try #4 replay win
    _run(
        ha,
        3,
        "restarted",
        4,
        [
            {"day_num": 1, "cats_bought": ["Greedy Cat"], "tower_upgrades": 0, "busted": True, "bust_reason": "noise"},
            {"day_num": 4, "cats_bought": [], "busted": True, "bust_reason": "noise", "stars_in_house": 1},
        ],
        shop_s3,
        final_tower_size=5,
    )
    _run(
        ha,
        3,
        "lost",
        25,
        [
            {"day_num": 1, "cats_bought": ["Fortune Cat"], "tower_upgrades": 1},
            {"day_num": 3, "cats_bought": ["Greedy Cat"], "busted": True, "bust_reason": "noise", "stars_in_house": 2},
        ],
        shop_s3,
        final_tower_size=6,
    )
    _run(
        ha,
        3,
        "won",
        16,
        [
            {"day_num": 1, "cats_bought": ["Fortune Cat"], "tower_upgrades": 1},
            {"day_num": 2, "cats_bought": ["Quiet Cat"], "tower_upgrades": 1},
            {"day_num": 16, "won": True, "stars_in_house": 4},
        ],
        shop_s3,
        final_tower_size=9,
        final_deck=["Chill Cat", "Fortune Cat", "Quiet Cat"],
        events=[
            {"seq": 1, "day_num": 1, "phase": "house", "action_type": "open_door", "payload": {"noise_before": 0, "noise_after": 0, "cats_inside": 1, "tower_size": 5}},
        ],
    )
    _run(
        ha,
        3,
        "won",
        13,
        [
            {"day_num": 1, "cats_bought": ["Quiet Cat"], "tower_upgrades": 1},
            {"day_num": 13, "won": True, "stars_in_house": 4},
        ],
        shop_s3,
        final_tower_size=8,
        final_deck=["Chill Cat", "Quiet Cat"],
    )

    # Bob on Scenario 3: Wins 1st try
    _run(
        hb,
        3,
        "won",
        19,
        [
            {"day_num": 2, "cats_bought": ["Quiet Cat"], "tower_upgrades": 1},
            {"day_num": 19, "won": True, "stars_in_house": 4},
        ],
        shop_s3,
        final_tower_size=8,
        final_deck=["Chill Cat", "Quiet Cat"],
    )

    # Cara on Scenario 3: 2 attempts, not yet won
    _run(
        hc,
        3,
        "lost",
        25,
        [{"day_num": 1, "cats_bought": ["Greedy Cat"], "stars_in_house": 3}],
        shop_s3,
        final_tower_size=6,
    )
    _run(
        hc,
        3,
        "abandoned",
        8,
        [{"day_num": 2, "cats_bought": ["Fortune Cat"], "stars_in_house": 1}],
        shop_s3,
        final_tower_size=5,
    )

    # Separate custom scenario run by Alice to verify scenario + custom code isolation
    _run(
        ha,
        6,
        "won",
        15,
        [{"day_num": 1, "cats_bought": ["Party Cat"]}, {"day_num": 15, "won": True, "stars_in_house": 4}],
        ["Party Cat", "Laser Cat"],
        scenario_code="6cfugb4ht",
        final_tower_size=7,
        final_deck=["Chill Cat", "Party Cat"],
    )

    # 1. Overview filtered by Scenario 3 vs Custom Code
    ov_s3 = client.get("/admin/api/overview?scenario_id=3", auth=_admin_auth()).json()
    assert ov_s3["scenario_id"] == 3
    assert ov_s3["total_players"] == 3
    assert ov_s3["players_won"] == 2
    assert ov_s3["total_runs"] == 7
    assert ov_s3["total_events"] == 1
    assert ov_s3["completed_win_rate"] == 60.0  # 3 wins / 5 completed

    ov_custom = client.get("/admin/api/overview?scenario_code=6CFU-GB4HT", auth=_admin_auth()).json()
    assert ov_custom["scenario_id"] == 6
    assert ov_custom["scenario_code"] == "6CFU-GB4HT"
    assert ov_custom["total_runs"] == 1
    assert ov_custom["total_players"] == 1

    # 2. Cats endpoint includes unbought shop cat (Laser Cat) + opening approach stats
    cats_s3 = client.get("/admin/api/cats?scenario_id=3", auth=_admin_auth()).json()
    assert cats_s3["total_runs"] == 7
    assert cats_s3["completed_runs"] == 5
    cat_map = {c["cat"]: c for c in cats_s3["cats"]}
    assert "Laser Cat" in cat_map
    assert cat_map["Laser Cat"]["offered_in_runs"] == 7
    assert cat_map["Laser Cat"]["all_runs_bought_in"] == 0
    assert cat_map["Laser Cat"]["balance_signal"] == "Unbought"
    assert cat_map["Quiet Cat"]["win_rate_when_bought"] == 100.0
    assert cat_map["Greedy Cat"]["win_rate_when_bought"] == 0.0
    assert any(o["cat"] == "Fortune Cat" for o in cats_s3["approach"]["top_openers"])
    assert cats_s3["approach"]["avg_final_tower_won"] > cats_s3["approach"]["avg_final_tower_lost"]

    # 3. Player Journeys endpoint on Scenario 3
    j_res = client.get("/admin/api/player-journeys?scenario_id=3", auth=_admin_auth())
    assert j_res.status_code == 200, j_res.text
    j_data = j_res.json()
    s = j_data["summary"]
    assert s["total_journeys"] == 3
    assert s["won_journeys"] == 2
    assert s["first_try_wins"] == 1
    assert s["multi_try_wins"] == 1
    assert s["not_won_journeys"] == 1
    assert s["avg_attempts_to_win"] == 2.0
    assert s["breakthrough_cats"] == [{"cat": "Quiet Cat", "count": 1}]
    assert s["dropped_cats"] == [{"cat": "Greedy Cat", "count": 1}]

    alice_j = next(x for x in j_data["journeys"] if x["player_name"] == "Alice")
    assert alice_j["attempts_to_first_win"] == 3
    assert alice_j["post_win_attempts"] == 1
    assert len(alice_j["attempts"]) == 3  # Post-win replay hidden by default
    assert alice_j["attempts"][2]["is_first_win"] is True
    assert alice_j["pivot"]["added_cats"] == ["Quiet Cat"]
    assert alice_j["pivot"]["dropped_cats"] == ["Greedy Cat"]
    assert alice_j["pivot"]["new_openers"] == ["Quiet Cat"]
    assert alice_j["pivot"]["avg_prior_busts"] == 1.5
    assert alice_j["pivot"]["win_busts"] == 0

    # With include_post_win=true, Alice's 4th replay attempt is included
    j_post = client.get(
        "/admin/api/player-journeys?scenario_id=3&outcome=multi_try_win&include_post_win=true",
        auth=_admin_auth(),
    ).json()
    assert len(j_post["journeys"]) == 1
    assert len(j_post["journeys"][0]["attempts"]) == 4
    assert j_post["journeys"][0]["attempts"][3]["is_post_win"] is True

    # Outcome filter: not_won returns only Cara
    j_not_won = client.get("/admin/api/player-journeys?scenario_id=3&outcome=not_won", auth=_admin_auth()).json()
    assert [x["player_name"] for x in j_not_won["journeys"]] == ["Cara"]
    assert j_not_won["journeys"][0]["best_stars"] == 3

    # Custom code filter isolates Alice's custom journey
    j_custom = client.get("/admin/api/player-journeys?scenario_code=6cfugb4ht", auth=_admin_auth()).json()
    assert len(j_custom["journeys"]) == 1
    assert j_custom["journeys"][0]["scenario_code"] == "6CFU-GB4HT"

    # Dashboard HTML contains new scenario filter & player journey UI
    html_res = client.get("/admin", auth=_admin_auth())
    assert html_res.status_code == 200
    assert "Player Scenario Journeys" in html_res.text
    assert "customCodeFilter" in html_res.text
    assert "approachStrip" in html_res.text


def test_public_player_progress_stats_page_and_api(client: TestClient) -> None:
    # Alice: 2 preset wins (1 mastered in 18d, 1 normal clear in 22d), 1 loss on Scenario 2, 1 custom win
    alice = _register(client, display_name="Alice", cat_name="Mochi")
    # Bob: 1 attempted (lost) run on Scenario 1
    bob = _register(client, display_name="Bob", cat_name="Taco")
    # Ghost: registered but 0 runs -> MUST be excluded!
    ghost = _register(client, display_name="ZeroRuns", cat_name="Ghost")
    # HiddenOnly: only has a hidden run -> MUST be excluded!
    hidden_only = _register(client, display_name="HiddenOnly", cat_name="")

    def _play_run(player: dict, scenario_id: int, status_val: str, days_played: int, deck: list[str], code: str = "") -> str:
        r = client.post(
            "/v1/runs",
            headers={"X-Player-Token": player["token"]},
            json={
                "scenario_id": scenario_id,
                "scenario_code": code,
                "shop_cats": ["Fortune Cat", "Chef Cat", "Party Cat"],
                "platform": "web_desktop",
            },
        )
        assert r.status_code == 201, r.text
        run_id = r.json()["run_id"]
        if status_val != "in_progress":
            f = client.post(
                f"/v1/runs/{run_id}/finish",
                headers={"X-Player-Token": player["token"]},
                json={
                    "status": status_val,
                    "days_played": days_played,
                    "days_failed": 1,
                    "final_tower_size": 12,
                    "final_deck": deck,
                    "total_popularity": 120,
                    "total_cash": 60,
                    "best_pop_day": 18,
                    "best_cash_day": 10,
                    "time_seconds": 300,
                    "winning_stars": 4 if status_val == "won" else 0,
                },
            )
            assert f.status_code == 200, f.text
        return run_id

    # Alice masters Scenario 1 (id=0, 18 days <= 20), clears Scenario 2 (id=3, 22 days), attempts Scenario 3 (id=1, lost), wins Custom
    _play_run(alice, 0, "won", 18, ["Chill Cat", "Fortune Cat", "Party Cat"])
    _play_run(alice, 3, "won", 22, ["Chill Cat", "Stonk Cat", "Party Cat"])
    _play_run(alice, 1, "lost", 25, ["Chill Cat"])
    _play_run(alice, 6, "won", 19, ["CopyCat", "Party Cat"], code="6CFU-GB4HT")

    # Bob loses once on Scenario 1
    _play_run(bob, 0, "lost", 25, ["Chill Cat"])

    # HiddenOnly plays a run that admin hides
    hid_run = _play_run(hidden_only, 0, "won", 17, ["Party Cat"])
    hide_res = client.post(f"/admin/api/runs/{hid_run}/hide", auth=_admin_auth(), json={"hidden": True})
    assert hide_res.status_code == 200

    # Public HTML page requires NO auth
    page_res = client.get("/stats")
    assert page_res.status_code == 200
    assert "CatGame" in page_res.text
    assert "/v1/stats/players" in page_res.text

    # Public JSON endpoint requires NO auth and excludes 0-run / hidden-only players
    api_res = client.get("/v1/stats/players")
    assert api_res.status_code == 200
    body = api_res.json()
    assert body["star_mastery_max_days"] == 20
    assert len(body["scenarios"]) == 10
    assert body["summary"]["total_players"] == 2
    assert body["summary"]["total_wins"] == 3
    assert body["summary"]["total_mastered_clears"] == 1

    names = [p["display_name"] for p in body["players"]]
    assert names == ["Alice", "Bob"]
    assert "ZeroRuns" not in names
    assert "HiddenOnly" not in names

    # Privacy check: recovery codes, tokens, and player IDs must NEVER leak
    raw_json = json.dumps(body)
    assert alice["recovery_code"] not in raw_json
    assert bob["recovery_code"] not in raw_json
    assert ghost["recovery_code"] not in raw_json
    assert "recovery_code" not in raw_json
    assert "player_id" not in raw_json

    alice_row = body["players"][0]
    assert alice_row["cat_name"] == "Mochi"
    assert alice_row["scenarios_cleared"] == 2
    assert alice_row["scenarios_mastered"] == 1
    assert alice_row["wins"] == 3
    assert alice_row["losses"] == 1
    assert alice_row["win_rate"] == 75.0
    assert alice_row["custom_wins"] == 1
    assert alice_row["cats_won_count"] == 5  # Chill, Fortune, Party, Stonk, CopyCat
    assert "3. Cat-Aclysm" in alice_row["current_target"]
    assert alice_row["preset_progress"][0]["status"] == "mastered"
    assert alice_row["preset_progress"][0]["fastest_clear"] == 18
    assert alice_row["preset_progress"][1]["status"] == "cleared"
    assert alice_row["preset_progress"][1]["fastest_clear"] == 22
    assert alice_row["preset_progress"][2]["status"] == "attempted"
    assert alice_row["preset_progress"][3]["status"] == "unplayed"

    bob_row = body["players"][1]
    assert bob_row["scenarios_cleared"] == 0
    assert bob_row["scenarios_mastered"] == 0
    assert bob_row["wins"] == 0
    assert bob_row["losses"] == 1
    assert "1. Classic Cat House" in bob_row["current_target"]


def test_public_single_player_stats_page_and_api(client: TestClient) -> None:
    al = _register(client, display_name="Al", cat_name="Rain + Churchie")
    bob = _register(client, display_name="Bob Cat", cat_name="Noodle")
    anon = _register(client, display_name="")

    def _finish(player: dict, sid: int, status_val: str, days_played: int, deck: list[str], badges: list[str] | None = None, code: str = "", is_random: bool = False) -> None:
        s = client.post(
            "/v1/runs",
            headers={"X-Player-Token": player["token"]},
            json={"scenario_id": sid, "scenario_code": code, "is_random": is_random},
        )
        assert s.status_code == 201, s.text
        rid = s.json()["run_id"]
        f = client.post(
            f"/v1/runs/{rid}/finish",
            headers={"X-Player-Token": player["token"]},
            json={
                "status": status_val,
                "days_played": days_played,
                "days_failed": 0 if status_val == "won" else 4,
                "final_tower_size": 18,
                "final_deck": deck,
                "total_popularity": 210,
                "total_cash": 140,
                "best_pop_day": 36,
                "best_cash_day": 22,
                "time_seconds": 420,
                "winning_stars": 4 if status_val == "won" else 0,
                "badges_earned": badges or [],
            },
        )
        assert f.status_code == 200, f.text

    _finish(al, 0, "won", 19, ["Chill Cat", "Fortune Cat", "Party Cat"], ["untouchable", "scaredy_cat"])
    _finish(al, 11, "won", 15, ["Chill Cat", "DJ Cat", "Party Cat"], ["untouchable", "speedrunner", "fastest_in_west"])
    _finish(al, 6, "won", 18, ["Chill Cat", "Party Cat"], ["random_win_1"], code="6CFU-GB4HT", is_random=True)
    _finish(al, 6, "lost", 25, ["Chill Cat"], ["so_close"], code="6CFU-GB4HT", is_random=False)
    _finish(bob, 0, "won", 22, ["Chill Cat", "Party Cat"], ["risk_taker"])
    _finish(anon, 0, "won", 18, ["Chill Cat"], ["untouchable"])

    # Case-insensitive HTML page returns 200 and includes separate Challenges and Badges sections
    html_res = client.get("/stats/al")
    assert html_res.status_code == 200
    assert "Al" in html_res.text
    assert "/v1/stats/players/" in html_res.text
    assert "challengesCard" in html_res.text
    assert "badgesCard" in html_res.text

    # Trailing slash on /stats/ redirects cleanly
    slash_res = client.get("/stats/", follow_redirects=False)
    assert slash_res.status_code == 307
    assert slash_res.headers["location"] == "/stats"

    # Case-insensitive API lookup returns rich player profile with separated challenges/badges and random streaks
    api_res = client.get("/v1/stats/players/al")
    assert api_res.status_code == 200, api_res.text
    data = api_res.json()
    assert data["total_players"] == 3
    assert data["total_badges_catalog"] == 39
    assert data["total_challenges_catalog"] == 8
    assert data["total_badges_only_catalog"] == 31
    assert len(data["badge_catalog"]) == 39
    by_id = {b["id"]: b for b in data["badge_catalog"]}
    assert by_id["what_are_the_odds"]["name"] == "What are the odds?"
    assert by_id["what_are_the_odds"]["tier"] == "rare"
    assert by_id["that_escalated_quickly"]["name"] == "That escalated quickly"
    assert by_id["that_escalated_quickly"]["tier"] == "rare"
    assert by_id["bamboozled"]["name"] == "BAMBOOZLED"
    assert by_id["bamboozled"]["tier"] == "rare"
    assert by_id["hangriest_cat"]["name"] == "Hangriest Cat"
    assert by_id["hangriest_cat"]["tier"] == "rare"
    assert by_id["spawn_camper"]["name"] == "Spawn Camper"
    assert by_id["spawn_camper"]["tier"] == "rare"
    assert by_id["know_when_to_hold_em"]["name"] == "Know When to Hold 'Em"
    assert by_id["know_when_to_hold_em"]["tier"] == "rare"
    assert by_id["know_when_to_fold_em"]["name"] == "Know When to Fold 'Em"
    assert by_id["know_when_to_fold_em"]["tier"] == "rare"
    assert by_id["speedrunner"]["tier"] == "rare"
    assert by_id["bouncer"]["tier"] == "rare"
    assert by_id["cat_hoarder"]["tier"] == "rare"
    assert by_id["skyscraper"]["tier"] == "rare"
    assert by_id["fastest_in_west"]["tier"] == "challenge"
    assert by_id["untouchable"]["tier"] == "challenge"
    assert by_id["ultimate_meowist"]["tier"] == "challenge"
    assert by_id["random_win_1"]["tier"] == "challenge"
    assert by_id["random_streak_5"]["tier"] == "challenge"
    assert by_id["random_streak_10"]["tier"] == "challenge"
    p = data["player"]
    assert p["rank"] == 1
    assert p["display_name"] == "Al"
    assert p["cat_name"] == "Rain + Churchie"
    assert p["scenarios_cleared"] == 2
    assert p["scenarios_mastered"] == 2
    assert p["wins"] == 3
    assert p["losses"] == 1
    assert p["custom_runs"] == 2
    assert p["custom_wins"] == 1
    assert p["random_wins"] == 1
    assert p["random_current_streak"] == 1
    assert p["random_best_streak"] == 1
    assert p["fastest_overall_win"]["days"] == 15
    assert p["best_pop_day"] == 36
    assert p["best_cash_day"] == 22
    assert p["challenges_seen_count"] == 3
    assert p["challenges_total_count"] == 4
    assert p["badges_only_seen_count"] == 3
    assert p["badges_only_total_count"] == 3
    assert p["badges_seen_count"] == 6
    assert p["badges_total_count"] == 7
    assert p["badges_earned"][0]["id"] == "untouchable"
    assert p["badges_earned"][0]["count"] == 2
    assert p["won_cats"][0]["name"] == "Chill Cat"
    assert p["won_cats"][0]["wins"] == 3
    assert len(p["recent_runs"]) == 4
    assert len(p["preset_progress"]) == 10

    # /v1/players/me/stats syncs random_stats streaks (restarting a random run resets current streak!)
    me_stats = client.get("/v1/players/me/stats", headers={"X-Player-Token": al["token"]}).json()
    assert me_stats["random_stats"]["wins"] == 1
    assert me_stats["random_stats"]["current_streak"] == 1
    assert me_stats["random_stats"]["best_streak"] == 1
    _finish(al, 6, "restarted", 3, ["Chill Cat"], [], code="6CFU-GB4HT", is_random=True)
    me_stats_after = client.get("/v1/players/me/stats", headers={"X-Player-Token": al["token"]}).json()
    assert me_stats_after["random_stats"]["current_streak"] == 0
    assert me_stats_after["random_stats"]["best_streak"] == 1

    # Privacy check: never expose recovery codes, tokens, or player IDs
    raw_json = json.dumps(data)
    assert al["recovery_code"] not in raw_json
    assert "recovery_code" not in raw_json
    assert "player_id" not in raw_json

    # URL-encoded names with spaces work cleanly
    space_res = client.get("/v1/stats/players/Bob%20Cat")
    assert space_res.status_code == 200
    assert space_res.json()["player"]["display_name"] == "Bob Cat"

    # Unknown and anonymous players return 404 (and HTML page still renders friendly not-found view with 404 status)
    assert client.get("/v1/stats/players/NobodyHere").status_code == 404
    assert client.get("/v1/stats/players/Anonymous%20Cat").status_code == 404
    missing_html = client.get("/stats/NobodyHere")
    assert missing_html.status_code == 404
    assert "NobodyHere" in missing_html.text


def test_rate_limiter_enforces_limits(client: TestClient) -> None:
    os.environ["RATE_LIMIT_ENABLED"] = "true"
    get_settings.cache_clear()
    rate_limiter.reset()
    try:
        for _ in range(10):
            r = client.post("/v1/players/recover", json={"recovery_code": "CAT-2222-3333-4444"})
            assert r.status_code == 404
        blocked = client.post("/v1/players/recover", json={"recovery_code": "CAT-2222-3333-4444"})
        assert blocked.status_code == 429
    finally:
        os.environ["RATE_LIMIT_ENABLED"] = "false"
        get_settings.cache_clear()
        rate_limiter.reset()


def test_alembic_initial_migration_applies_cleanly(tmp_path: Path) -> None:
    from alembic import command
    from alembic.config import Config

    db_file = tmp_path / "alembic_check.db"
    os.environ["DATABASE_URL"] = f"sqlite+pysqlite:///{db_file}"
    get_settings.cache_clear()

    backend_dir = Path(__file__).resolve().parent.parent
    cfg = Config(str(backend_dir / "alembic.ini"))
    cfg.set_main_option("script_location", str(backend_dir / "alembic"))
    command.upgrade(cfg, "head")
    command.downgrade(cfg, "base")
    command.upgrade(cfg, "head")

    os.environ["DATABASE_URL"] = "sqlite+pysqlite:///:memory:"
    get_settings.cache_clear()


def test_player_wall_color_persistence_and_dashboards(client: TestClient) -> None:
    # Register player with default Soft Sage Green wall color
    r1 = client.post(
        "/v1/players/register",
        json={
            "display_name": "SageFan",
            "cat_name": "Mochi",
            "wall_color": "#8ca98c",
            "platform": "web_desktop",
        },
    )
    assert r1.status_code == 201, r1.text
    p1 = r1.json()
    assert p1["wall_color"] == "#8CA98C"

    # Update to a custom color wheel hex via PATCH /v1/players/me
    patch_ok = client.patch(
        "/v1/players/me",
        headers={"X-Player-Token": p1["token"]},
        json={"wall_color": "#ab45cd"},
    )
    assert patch_ok.status_code == 200, patch_ok.text
    assert patch_ok.json()["wall_color"] == "#AB45CD"

    # Invalid color is rejected with 422
    patch_bad = client.patch(
        "/v1/players/me",
        headers={"X-Player-Token": p1["token"]},
        json={"wall_color": "javascript:alert(1)"},
    )
    assert patch_bad.status_code == 422

    # GET /v1/players/me and /v1/players/me/stats return persisted wall_color
    me = client.get("/v1/players/me", headers={"X-Player-Token": p1["token"]}).json()
    assert me["wall_color"] == "#AB45CD"
    me_stats = client.get("/v1/players/me/stats", headers={"X-Player-Token": p1["token"]}).json()
    assert me_stats["wall_color"] == "#AB45CD"

    # Device recovery returns the saved wall_color so linked devices inherit it
    rec = client.post(
        "/v1/players/recover",
        json={"recovery_code": p1["recovery_code"], "platform": "web_mobile"},
    )
    assert rec.status_code == 200, rec.text
    assert rec.json()["wall_color"] == "#AB45CD"

    # Second player with a preset color + a finished run so both appear in /admin and /stats
    r2 = client.post(
        "/v1/players/register",
        json={"display_name": "NavyCat", "cat_name": "Luna", "wall_color": "#526980"},
    )
    assert r2.status_code == 201
    p2 = r2.json()
    for p in (p1, p2):
        s = client.post(
            "/v1/runs",
            headers={"X-Player-Token": p["token"]},
            json={"scenario_id": 0, "shop_cats": ["Chill Cat", "Party Cat"]},
        ).json()
        client.post(
            f"/v1/runs/{s['run_id']}/finish",
            headers={"X-Player-Token": p["token"]},
            json={"status": "won", "days_played": 20, "final_deck": ["Chill Cat", "Party Cat"]},
        )

    # Admin API returns wall_color, wall_color_name, and wall_color_summary counts
    admin_res = client.get("/admin/api/players", auth=_admin_auth())
    assert admin_res.status_code == 200, admin_res.text
    admin_data = admin_res.json()
    by_name = {row["display_name"]: row for row in admin_data["players"]}
    assert by_name["SageFan"]["wall_color"] == "#AB45CD"
    assert by_name["SageFan"]["wall_color_name"] == "Custom"
    assert by_name["NavyCat"]["wall_color"] == "#526980"
    assert by_name["NavyCat"]["wall_color_name"] == "Deep Slate Navy"
    summary_by_hex = {c["hex"]: c for c in admin_data["wall_color_summary"]}
    assert summary_by_hex["#AB45CD"]["players"] == 1
    assert summary_by_hex["#526980"]["players"] == 1

    # Public /v1/stats/players also exposes wall_color cleanly
    stats_res = client.get("/v1/stats/players")
    assert stats_res.status_code == 200, stats_res.text
    s_by_name = {row["display_name"]: row for row in stats_res.json()["players"]}
    assert s_by_name["SageFan"]["wall_color"] == "#AB45CD"
    assert s_by_name["NavyCat"]["wall_color"] == "#526980"
    assert s_by_name["NavyCat"]["wall_color_name"] == "Deep Slate Navy"


def test_public_run_summary_share_link_and_assets(client: TestClient) -> None:
    p = _register(client, display_name="Al", cat_name="Rain + Churchie")
    h = {"X-Player-Token": p["token"]}

    # 1. Starting a run returns a clean unique 8-char share_id
    start = client.post(
        "/v1/runs",
        headers=h,
        json={
            "scenario_id": 2,
            "shop_cats": ["DJ Cat", "Roomba Cat", "Party Cat", "Maracas Cat"],
            "platform": "web_desktop",
        },
    )
    assert start.status_code == 201, start.text
    start_data = start.json()
    run_id = start_data["run_id"]
    share_id = start_data["share_id"]
    assert len(share_id) == 8
    assert share_id.isalnum() and share_id == share_id.lower()

    # 2. Finish run with rich daily history (including bamboozled bust, IOU, purchases) & summary_data
    fin = client.post(
        f"/v1/runs/{run_id}/finish",
        headers=h,
        json={
            "status": "won",
            "days_played": 19,
            "days_failed": 2,
            "final_tower_size": 18,
            "final_deck": ["Chill Cat", "Roomba Cat", "DJ Cat", "DJ Cat", "Party Cat", "Party Cat", "Party Cat", "Party Cat"],
            "badges_earned": ["speedrunner", "nine_lives"],
            "total_popularity": 265,
            "total_cash": 144,
            "best_pop_day": 38,
            "best_cash_day": 24,
            "time_seconds": 312,
            "winning_stars": 4,
            "summary_data": {
                "pop_mvp": {"name": "Roomba Cat", "value": 84, "copies": 4},
                "cash_mvp": {"name": "DJ Cat", "value": 98, "copies": 2},
                "highlights": [
                    {
                        "id": "nine_lives",
                        "kind": "badge",
                        "tier": "rare",
                        "title": "BADGE",
                        "name": "Nine Lives",
                        "subtitle": "Survived 9 risky draws in a row!",
                        "detail": "9 streak",
                        "badge_text": "9×",
                        "accent": "green",
                        "cat_name": "",
                        "tooltip": "[b]Nine Lives[/b]\nSurvived 9 risky draws in a row!",
                    },
                    {
                        "id": "ability_mvp",
                        "kind": "stat",
                        "tier": "",
                        "title": "ABILITY MVP",
                        "name": "Maracas Cat",
                        "subtitle": "",
                        "detail": "7 uses",
                        "badge_text": "",
                        "accent": "purple",
                        "cat_name": "Maracas Cat",
                        "tooltip": "[b]Ability MVP[/b]\nActivated Maracas Cat 7 times.",
                    },
                ],
                "first_mastered": True,
                "first_gold_starred": False,
                "streak_label": "Win Streak:",
                "streak_current": 3,
                "streak_best": 5,
                "winning_stars": 4,
            },
            "days": [
                {
                    "day_num": 1,
                    "pop_earned": 6,
                    "cash_earned": 3,
                    "busted": False,
                    "cats_bought": ["DJ Cat", "DJ Cat"],
                    "tower_upgrades": 1,
                },
                {
                    "day_num": 2,
                    "pop_earned": 0,
                    "cash_earned": 0,
                    "busted": True,
                    "bust_reason": "bamboozled",
                    "cats_bought": [],
                    "tower_upgrades": 0,
                },
                {
                    "day_num": 19,
                    "pop_earned": 34,
                    "cash_earned": 20,
                    "busted": False,
                    "won": True,
                    "stars_in_house": 4,
                    "cats_bought": [],
                    "tower_upgrades": 0,
                },
            ],
        },
    )
    assert fin.status_code == 200, fin.text
    assert fin.json()["share_id"] == share_id

    # 3. Public JSON summary endpoint resolves by both short share_id AND full UUID
    api_short = client.get(f"/v1/runs/{share_id}/summary")
    assert api_short.status_code == 200, api_short.text
    payload = api_short.json()
    assert payload["share_id"] == share_id
    assert payload["share_path"] == f"/runs/{share_id}"
    assert payload["status"] == "won"
    assert payload["player"]["display_name"] == "Al"
    assert payload["player"]["profile_url"] == "/stats/Al"
    assert payload["stats"]["days_played"] == 19
    assert payload["stats"]["days_left"] == 6
    assert payload["stats"]["cats_bought_total"] == 2
    assert payload["stats"]["tower_upgrades_total"] == 1
    assert payload["mastery"]["first_mastered"] is True
    assert payload["streak"] == {"label": "Win Streak:", "current": 3, "best": 5}
    assert payload["mvps"]["pop"]["name"] == "Roomba Cat"
    assert payload["mvps"]["pop"]["icon_url"] == "/v1/assets/icons/roomba_cat.png"
    assert payload["mvps"]["cash"]["name"] == "DJ Cat"
    assert payload["mvps"]["cash"]["icon_url"] == "/v1/assets/icons/dj_cat.png"
    assert [h["id"] for h in payload["highlights"]] == ["nine_lives", "ability_mvp", "speedrunner"]
    assert payload["highlights"][0]["tooltip"] == "Nine Lives\nSurvived 9 risky draws in a row!"
    assert payload["highlights"][1]["icon_url"] == "/v1/assets/icons/maracas_cat.png"
    assert payload["highlights"][2]["subtitle"] == "Cleared in 19 days!"
    assert payload["highlights"][2]["detail"] == "19 days"
    assert [b["id"] for b in payload["badges_earned"]] == ["nine_lives", "speedrunner"]
    assert payload["badges_earned"][0]["subtitle"] == "Survived 9 risky draws in a row!"
    assert payload["badges_earned"][0]["detail"] == "9 streak"
    assert payload["badges_earned"][1]["subtitle"] == "Cleared in 19 days!"
    assert len(payload["days"]) == 3
    assert payload["days"][0]["cats_bought"] == [
        {"name": "DJ Cat", "icon_url": "/v1/assets/icons/dj_cat.png", "star": False, "count": 2}
    ]
    assert payload["days"][1]["bust_reason"] == "bamboozled"
    assert "DJ Cat" in payload["cat_catalog"]

    api_uuid = client.get(f"/v1/runs/{run_id}/summary")
    assert api_uuid.status_code == 200
    assert api_uuid.json()["share_id"] == share_id

    # 4. SSR HTML page renders with OpenGraph tags + scrollable highlights + stacked full badge cards
    html_res = client.get(f"/runs/{share_id}")
    assert html_res.status_code == 200
    assert "Al beat 4. Magic &amp; Quantum in 19 days!" in html_res.text
    assert 'property="og:title"' in html_res.text
    assert "Run Stats Timeline" in html_res.text
    assert "highlights-scroll" in html_res.text
    assert "badges-full-stack" in html_res.text
    assert "badges-strip" not in html_res.text
    assert share_id in html_res.text

    # 5. Cat & Tower PNG assets serve cleanly and reject path traversal
    icon_dj = client.get("/v1/assets/icons/dj_cat.png")
    assert icon_dj.status_code == 200
    assert icon_dj.headers["content-type"] == "image/png"
    icon_tower = client.get("/v1/assets/icons/tower_upgrade.png")
    assert icon_tower.status_code == 200
    icon_scaredy = client.get("/v1/assets/icons/meow_sweats2.png")
    assert icon_scaredy.status_code == 200
    assert client.get("/v1/assets/icons/not_a_real_cat.png").status_code == 404
    assert client.get("/v1/assets/icons/../cat_catalog.json").status_code == 404

    # 6. /v1/stats/players/{name} links recent_runs to /runs/{share_id}
    pstats = client.get("/v1/stats/players/Al")
    assert pstats.status_code == 200, pstats.text
    recent = pstats.json()["player"]["recent_runs"]
    assert len(recent) == 1
    assert recent[0]["share_id"] == share_id
    assert recent[0]["run_url"] == f"/runs/{share_id}"

    # 7. Legacy run without summary_data gracefully synthesizes ALL badges in priority order + ability MVP
    legacy_start = client.post("/v1/runs", headers=h, json={"scenario_id": 0, "shop_cats": ["Fisher Cat"]}).json()
    legacy_id = legacy_start["run_id"]
    legacy_share = legacy_start["share_id"]
    leg_fin = client.post(
        f"/v1/runs/{legacy_id}/finish",
        headers=h,
        json={
            "status": "won",
            "days_played": 14,
            "days_failed": 0,
            "final_tower_size": 21,
            "final_deck": ["Chill Cat"] * 26,
            "winning_stars": 4,
            "badges_earned": ["cat_hoarder", "skyscraper", "speedrunner", "scaredy_cat", "untouchable", "fastest_in_west"],
            "events": [
                {"seq": 1, "day_num": 1, "phase": "house", "action_type": "use_ability", "payload": {"source_cat": "Fisher Cat"}}
            ],
        },
    )
    assert leg_fin.status_code == 200, leg_fin.text
    leg_sum = client.get(f"/v1/runs/{legacy_share}/summary").json()
    hi_ids = [item["id"] for item in leg_sum["highlights"]]
    assert hi_ids == [
        "fastest_in_west",
        "scaredy_cat",
        "ability_mvp",
        "untouchable",
        "speedrunner",
        "cat_hoarder",
        "skyscraper",
    ]
    scaredy_item = next(x for x in leg_sum["highlights"] if x["id"] == "scaredy_cat")
    assert scaredy_item["icon_url"] == "/v1/assets/icons/meow_sweats2.png"
    assert [b["id"] for b in leg_sum["badges_earned"]] == [
        "fastest_in_west",
        "untouchable",
        "scaredy_cat",
        "speedrunner",
        "cat_hoarder",
        "skyscraper",
    ]
    assert leg_sum["badges_earned"][0]["detail"] == "14 days"
    assert leg_sum["badges_earned"][4]["detail"] == "26 cats"
    assert leg_sum["badges_earned"][5]["detail"] == "21 slots"

    # 7b. Run with legacy 3-item summary_data.highlights merges all extra badges_earned & preserves per-run badge details
    top3_start = client.post("/v1/runs", headers=h, json={"scenario_id": 7, "shop_cats": ["DJ Cat"]}).json()
    top3_id = top3_start["run_id"]
    top3_share = top3_start["share_id"]
    top3_fin = client.post(
        f"/v1/runs/{top3_id}/finish",
        headers=h,
        json={
            "status": "won",
            "days_played": 19,
            "days_failed": 3,
            "final_tower_size": 21,
            "final_deck": ["DJ Cat"] * 26,
            "winning_stars": 4,
            "badges_earned": ["over_9000", "overcaffeinated", "paparazzi", "risk_taker", "speedrunner", "cat_hoarder", "skyscraper"],
            "summary_data": {
                "risky_draws_attempted": 11,
                "risky_draws_survived": 8,
                "best_risky_streak": 6,
                "highlights": [
                    {
                        "id": "over_9000",
                        "kind": "badge",
                        "tier": "rare",
                        "title": "BADGE",
                        "name": "Over 9000!",
                        "subtitle": "DJ Cat reached 25 base Pop!",
                        "detail": "25 Pop",
                        "badge_text": "9K+",
                        "accent": "pop",
                        "cat_name": "DJ Cat",
                        "tooltip": "[b]Over 9000![/b]\nPermanently powered up DJ Cat to 25 base Popularity.",
                    },
                    {
                        "id": "overcaffeinated",
                        "kind": "badge",
                        "tier": "rare",
                        "title": "BADGE",
                        "name": "Overcaffeinated",
                        "subtitle": "Barista refreshed 9 cats in one sip!",
                        "detail": "9 cats",
                        "badge_text": "×9",
                        "accent": "amber",
                        "cat_name": "Barista Cat",
                        "tooltip": "[b]Overcaffeinated[/b]\nBarista Cat refreshed 9 abilities.",
                    },
                    {
                        "id": "ability_mvp",
                        "kind": "stat",
                        "tier": "",
                        "title": "ABILITY MVP",
                        "name": "Photographer Cat",
                        "subtitle": "",
                        "detail": "32 uses",
                        "badge_text": "",
                        "accent": "purple",
                        "cat_name": "Photographer Cat",
                        "tooltip": "[b]Ability MVP[/b]\nActivated Photographer Cat 32 times.",
                    },
                ],
            },
        },
    )
    assert top3_fin.status_code == 200, top3_fin.text
    top3_sum = client.get(f"/v1/runs/{top3_share}/summary").json()
    assert [h["id"] for h in top3_sum["highlights"]] == [
        "over_9000",
        "overcaffeinated",
        "ability_mvp",
        "paparazzi",
        "risk_taker",
        "speedrunner",
        "cat_hoarder",
        "skyscraper",
    ]
    assert top3_sum["highlights"][4]["subtitle"] == "Survived 6 risky draws in a row!"
    assert top3_sum["highlights"][4]["detail"] == "8/11"
    # Bottom badges_earned reuses DJ Cat portrait + per-run subtitle from Over 9000! highlight
    assert top3_sum["badges_earned"][0]["id"] == "over_9000"
    assert top3_sum["badges_earned"][0]["icon_url"] == "/v1/assets/icons/dj_cat.png"
    assert top3_sum["badges_earned"][0]["subtitle"] == "DJ Cat reached 25 base Pop!"
    assert top3_sum["badges_earned"][0]["detail"] == "25 Pop"

    # 7c. Synthesized highlights and static cat icons for Hangriest Cat, Spawn Camper, and Gambler badges
    new_badges_start = client.post(
        "/v1/runs",
        headers=h,
        json={"scenario_id": 8, "shop_cats": ["Hangry Cat", "Vampire Cat", "Gambler Cat"], "platform": "web_desktop"},
    )
    assert new_badges_start.status_code == 201
    new_badges_run_id = new_badges_start.json()["run_id"]
    new_badges_share = new_badges_start.json()["share_id"]
    new_badges_fin = client.post(
        f"/v1/runs/{new_badges_run_id}/finish",
        headers=h,
        json={
            "status": "won",
            "days_played": 22,
            "days_failed": 1,
            "final_tower_size": 12,
            "final_deck": ["Hangry Cat", "Vampire Cat", "Gambler Cat"],
            "badges_earned": [
                "what_are_the_odds",
                "that_escalated_quickly",
                "hangriest_cat",
                "spawn_camper",
                "know_when_to_hold_em",
                "know_when_to_fold_em",
            ],
            "winning_stars": 4,
            "summary_data": {
                "day_one_triple_roomba": True,
                "first_cat_busts": 1,
                "first_cat_bust_name": "King Cat",
                "hangry_boots": 28,
                "starter_cats_vampired": 10,
                "max_single_cat_base_cash": 34,
                "max_single_cat_base_cash_name": "Fat Cat",
                "gamble_cats_deleted": 3,
            },
        },
    )
    assert new_badges_fin.status_code == 200, new_badges_fin.text
    nb_sum = client.get(f"/v1/runs/{new_badges_share}/summary").json()
    nb_by_id = {b["id"]: b for b in nb_sum["badges_earned"]}
    assert nb_by_id["what_are_the_odds"]["name"] == "What are the odds?"
    assert nb_by_id["what_are_the_odds"]["subtitle"] == "First 3 draws of Day 1 were all Roomba Cats!"
    assert nb_by_id["what_are_the_odds"]["detail"] == "Day 1 · 3×"
    assert nb_by_id["what_are_the_odds"]["icon_url"] == "/v1/assets/icons/roomba_cat.png"
    assert nb_by_id["that_escalated_quickly"]["name"] == "That escalated quickly"
    assert nb_by_id["that_escalated_quickly"]["subtitle"] == "Busted a day on the very first cat!"
    assert nb_by_id["that_escalated_quickly"]["detail"] == "1st Cat"
    assert nb_by_id["that_escalated_quickly"]["icon_url"] == "/v1/assets/icons/king_cat.png"
    assert nb_by_id["hangriest_cat"]["subtitle"] == "Hangry Cat booted 28 cats!"
    assert nb_by_id["hangriest_cat"]["detail"] == "28 boots"
    assert nb_by_id["hangriest_cat"]["icon_url"] == "/v1/assets/icons/hangry_cat.png"
    assert nb_by_id["spawn_camper"]["subtitle"] == "Turned all 10 starter cats into Spawn!"
    assert nb_by_id["spawn_camper"]["detail"] == "10/10"
    assert nb_by_id["spawn_camper"]["icon_url"] == "/v1/assets/icons/vampire_cat.png"
    assert nb_by_id["know_when_to_hold_em"]["subtitle"] == "Fat Cat reached $34 Cash!"
    assert nb_by_id["know_when_to_hold_em"]["detail"] == "$34"
    assert nb_by_id["know_when_to_hold_em"]["icon_url"] == "/v1/assets/icons/gambler_cat.png"
    assert nb_by_id["know_when_to_fold_em"]["subtitle"] == "Gambler deleted 3 cats from deck!"
    assert nb_by_id["know_when_to_fold_em"]["detail"] == "3 lost"
    assert nb_by_id["know_when_to_fold_em"]["icon_url"] == "/v1/assets/icons/gambler_cat.png"
    for icon_path in ("/v1/assets/icons/roomba_cat.png", "/v1/assets/icons/king_cat.png", "/v1/assets/icons/hangry_cat.png", "/v1/assets/icons/vampire_cat.png", "/v1/assets/icons/gambler_cat.png"):
        icon_res = client.get(icon_path)
        assert icon_res.status_code == 200
        assert icon_res.headers["content-type"].startswith("image/png")

    # 8. Hidden runs and unknown keys return 404 on both API and HTML page
    hide_res = client.post(
        f"/admin/api/runs/{run_id}/hide",
        auth=_admin_auth(),
        json={"hidden": True},
    )
    assert hide_res.status_code == 200
    assert client.get(f"/v1/runs/{share_id}/summary").status_code == 404
    assert client.get(f"/runs/{share_id}").status_code == 404
    assert client.get("/v1/runs/doesnotexist/summary").status_code == 404
    not_found_html = client.get("/runs/doesnotexist")
    assert not_found_html.status_code == 404
    assert "Run Not Found" in not_found_html.text
