from __future__ import annotations

import json
import os
from typing import Any, Dict, List, Optional

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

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


def _register(client: TestClient, display_name: str = "CatTester", cat_name: str = "Mochi") -> Dict[str, Any]:
    r = client.post(
        "/v1/players/register",
        json={"display_name": display_name, "cat_name": cat_name, "platform": "web_desktop"},
    )
    assert r.status_code == 201, r.text
    return r.json()


def _create_run(
    client: TestClient,
    token: str,
    scenario_id: int = 0,
    status: str = "won",
    days_played: int = 18,
    shop_cats: Optional[List[str]] = None,
    final_deck: Optional[List[str]] = None,
    days: Optional[List[Dict[str, Any]]] = None,
    events: Optional[List[Dict[str, Any]]] = None,
    summary_data: Optional[Dict[str, Any]] = None,
    scenario_code: str = "",
    is_random: bool = False,
    final_tower_size: int = 10,
) -> str:
    headers = {"X-Player-Token": token}
    start_res = client.post(
        "/v1/runs",
        headers=headers,
        json={
            "scenario_id": scenario_id,
            "scenario_code": scenario_code,
            "is_random": is_random,
            "shop_cats": shop_cats if shop_cats is not None else [],
            "platform": "web_desktop",
        },
    )
    assert start_res.status_code == 201, start_res.text
    run_id = start_res.json()["run_id"]

    if status == "in_progress":
        if days or events:
            fl = client.post(
                f"/v1/runs/{run_id}/flush",
                headers=headers,
                json={"days": days or [], "events": events or []},
            )
            assert fl.status_code == 200, fl.text
        return run_id

    fin_res = client.post(
        f"/v1/runs/{run_id}/finish",
        headers=headers,
        json={
            "status": status,
            "days_played": days_played,
            "final_tower_size": final_tower_size,
            "final_deck": final_deck if final_deck is not None else [],
            "winning_stars": 4 if status == "won" else 0,
            "summary_data": summary_data if summary_data is not None else {},
            "days": days or [],
            "events": events or [],
        },
    )
    assert fin_res.status_code == 200, fin_res.text
    return run_id


def test_cat_stats_auth_empty_state_and_non_completed_exclusion(client: TestClient) -> None:
    # Unauthenticated rejected
    assert client.get("/v1/players/me/cat-stats").status_code == 401

    p = _register(client, display_name="EmptyCat")
    headers = {"X-Player-Token": p["token"]}

    res = client.get("/v1/players/me/cat-stats", headers=headers)
    assert res.status_code == 200, res.text
    cs = res.json()

    assert cs["max_days"] == 25
    assert cs["completed_runs"] == 0
    assert cs["runs_with_exact_impact"] == 0
    assert cs["runs_with_estimated_impact"] == 0
    assert cs["min_offered_threshold"] == 1
    assert cs["scenarios"] == [{"key": "all", "label": "All Scenarios", "scenario_id": None, "runs": 0, "wins": 0}]
    assert cs["playstyle"] == {
        "completed_runs": 0,
        "avg_final_deck_size": None,
        "avg_cats_bought": None,
        "avg_tower_size": None,
        "unique_shop_cats_drafted": 0,
        "total_shop_cats": 51,
    }
    assert cs["spotlights"]["favorites"] == []
    assert cs["spotlights"]["most_avoided"] == []
    assert cs["spotlights"]["biggest_carry"] is None
    assert cs["synergy_pairs"] == []
    # Exactly 54 playable cats (40 shop + 11 star + 3 starters), no BaseCat and no unseen summons
    assert len(cs["cats"]) == 54
    names = {c["name"] for c in cs["cats"]}
    assert "BaseCat" not in names
    assert "Pikachu Cat" not in names
    assert {"Chill Cat", "Roomba Cat", "Fat Cat"}.issubset(names)

    # In-progress, restarted, abandoned, and hidden runs MUST be excluded
    _create_run(client, p["token"], scenario_id=0, status="in_progress", shop_cats=["Fortune Cat"])
    _create_run(client, p["token"], scenario_id=0, status="restarted", days_played=4, shop_cats=["Fortune Cat"], final_deck=["Fortune Cat"])
    _create_run(client, p["token"], scenario_id=0, status="abandoned", days_played=1, shop_cats=["Fortune Cat"], final_deck=["Fortune Cat"])
    hidden_run = _create_run(client, p["token"], scenario_id=0, status="won", days_played=16, shop_cats=["Fortune Cat"], final_deck=["Fortune Cat"])
    hide_res = client.post(f"/admin/api/runs/{hidden_run}/hide", auth=("testadmin", "supersecret"), json={"hidden": True})
    assert hide_res.status_code == 200

    cs_after = client.get("/v1/players/me/cat-stats", headers=headers).json()
    assert cs_after["completed_runs"] == 0
    assert all(c["runs_offered"] == 0 and c["runs_picked"] == 0 for c in cs_after["cats"])


def test_cat_stats_drafting_favorites_avoided_per_scenario_and_starters(client: TestClient) -> None:
    p = _register(client, display_name="Drafter")
    tok = p["token"]
    s0_shop = ["Fortune Cat", "Chef Cat", "Thief Cat", "Popcorn Cat", "Party Cat"]
    s3_shop = ["Fortune Cat", "Pirate Cat", "Princess Donut", "Party Cat", "Ghostbuster Cat"]
    starters = ["Chill Cat"] * 4 + ["Roomba Cat"] * 4 + ["Fat Cat"] * 2

    # 3 runs of Scenario 0:
    # - Fortune Cat: picked 3/3 (copies 2, 1, 3 -> avg 2.00)
    # - Popcorn Cat: picked 2/3 (copies 1, 2, 0 -> avg 1.00, when picked 1.50)
    # - Party Cat (star): picked 3/3 (copies 4, 4, 2 -> avg 3.33)
    # - Chef Cat: picked 1/3 (copies 1, 0, 0 -> avg 0.33)
    # - Thief Cat: picked 0/3 (copies 0, 0, 0 -> avg 0.00)
    _create_run(
        client, tok, scenario_id=0, status="won", days_played=17, shop_cats=s0_shop, final_tower_size=10,
        final_deck=starters + ["Fortune Cat", "Fortune Cat", "Popcorn Cat", "Chef Cat"] + ["Party Cat"] * 4,
        days=[{"day_num": 1, "cats_bought": ["Fortune Cat", "Popcorn Cat"]}, {"day_num": 3, "cats_bought": ["Fortune Cat", "Chef Cat"]}],
    )
    _create_run(
        client, tok, scenario_id=0, status="won", days_played=19, shop_cats=s0_shop, final_tower_size=12,
        final_deck=starters + ["Fortune Cat", "Popcorn Cat", "Popcorn Cat"] + ["Party Cat"] * 4,
        days=[{"day_num": 2, "cats_bought": ["Fortune Cat", "Popcorn Cat"]}, {"day_num": 5, "cats_bought": ["Popcorn Cat"]}],
    )
    _create_run(
        client, tok, scenario_id=0, status="lost", days_played=25, shop_cats=s0_shop, final_tower_size=8,
        final_deck=starters + ["Fortune Cat"] * 3 + ["Party Cat"] * 2,
        days=[{"day_num": 4, "cats_bought": ["Fortune Cat", "Fortune Cat", "Fortune Cat"]}],
    )

    # 1 run of Scenario 3 (Cat Heist): Fortune Cat skipped, Pirate Cat picked
    _create_run(
        client, tok, scenario_id=3, status="won", days_played=20, shop_cats=s3_shop, final_tower_size=14,
        final_deck=starters + ["Pirate Cat", "Pirate Cat"] + ["Ghostbuster Cat"] * 4,
        days=[{"day_num": 2, "cats_bought": ["Pirate Cat", "Pirate Cat"]}],
    )

    # 1 Blind Random run & 1 Custom run (testing scenario grouping)
    _create_run(
        client, tok, scenario_id=6, scenario_code="6CFU-GB4HT", is_random=True, status="won", days_played=18,
        shop_cats=["DJ Cat", "Box Cat"], final_tower_size=11,
        final_deck=starters + ["DJ Cat"] + ["Box Cat"] * 4,
    )
    _create_run(
        client, tok, scenario_id=6, scenario_code="6CFU-GB4HT", is_random=False, status="lost", days_played=25,
        shop_cats=["DJ Cat", "Box Cat"], final_tower_size=9,
        final_deck=starters + ["Box Cat"],
    )

    cs = client.get("/v1/players/me/cat-stats", headers={"X-Player-Token": tok}).json()
    assert cs["completed_runs"] == 6
    assert cs["min_offered_threshold"] == 3
    assert [s["key"] for s in cs["scenarios"]] == ["all", "preset:0", "preset:3", "random", "custom"]
    assert cs["scenarios"][0]["runs"] == 6
    assert cs["scenarios"][0]["wins"] == 4
    assert cs["scenarios"][3]["label"] == "Blind Random"
    assert cs["scenarios"][4]["label"] == "Custom Scenarios"

    by_name = {c["name"]: c for c in cs["cats"]}

    # Fortune Cat across all scenarios (3/4 offered) and specifically in preset:0 (3/3, avg 2.0) and preset:3 (0/1, avg 0.0)
    fc = by_name["Fortune Cat"]
    assert fc["runs_offered"] == 4
    assert fc["runs_picked"] == 3
    assert fc["total_final_copies"] == 6
    assert fc["avg_final_deck_copies"] == 1.5
    assert fc["avg_copies_when_picked"] == 2.0
    assert fc["pick_rate"] == 0.75
    assert fc["by_scenario"]["preset:0"]["runs_offered"] == 3
    assert fc["by_scenario"]["preset:0"]["avg_final_deck_copies"] == 2.0
    assert fc["by_scenario"]["preset:0"]["pick_rate"] == 1.0
    assert fc["by_scenario"]["preset:3"]["runs_offered"] == 1
    assert fc["by_scenario"]["preset:3"]["runs_picked"] == 0
    assert fc["by_scenario"]["preset:3"]["avg_final_deck_copies"] == 0.0

    # Thief Cat: 0/3 offered -> top Most Avoided
    tc = by_name["Thief Cat"]
    assert tc["runs_offered"] == 3
    assert tc["runs_picked"] == 0
    assert tc["avg_final_deck_copies"] == 0.0
    assert tc["pick_rate"] == 0.0
    assert cs["spotlights"]["most_avoided"][0]["name"] == "Thief Cat"

    # Favorites: Fortune Cat / Party Cat (both offered >= 3, highest pick_rate & avg copies)
    fav_names = [f["name"] for f in cs["spotlights"]["favorites"]]
    assert "Party Cat" in fav_names or "Fortune Cat" in fav_names
    assert cs["spotlights"]["favorite_star"]["name"] == "Party Cat"

    # Starters: offered in all 6 runs, in by_scenario, NEVER in shop spotlights or synergy_pairs
    chill = by_name["Chill Cat"]
    assert chill["category"] == "starter"
    assert chill["runs_offered"] == 6
    assert chill["avg_final_deck_copies"] == 4.0
    assert set(chill["by_scenario"].keys()) == {"preset:0", "preset:3", "random", "custom"}
    for sp_list_key in ("favorites", "most_avoided", "top_pop_impact", "top_cash_impact"):
        for item in cs["spotlights"][sp_list_key]:
            assert item["name"] not in {"Chill Cat", "Roomba Cat", "Fat Cat"}
    for pair in cs["synergy_pairs"]:
        assert pair["cat_a"] not in {"Chill Cat", "Roomba Cat", "Fat Cat"}
        assert pair["cat_b"] not in {"Chill Cat", "Roomba Cat", "Fat Cat"}

    # Playstyle checks
    ps = cs["playstyle"]
    assert ps["completed_runs"] == 6
    assert ps["avg_tower_size"] == round((10 + 12 + 8 + 14 + 11 + 9) / 6, 1)
    assert ps["unique_shop_cats_drafted"] >= 7
    assert ps["total_shop_cats"] == 51


def test_cat_stats_canonicalization_and_empty_shop_cats_fallbacks(client: TestClient) -> None:
    p = _register(client, display_name="CanonCat")
    tok = p["token"]

    # Run 1: Legacy snake_case shop_cats + CopyCat/Kirby transforms + curly apostrophe
    _create_run(
        client, tok, scenario_id=2, status="won", days_played=18,
        shop_cats=["quiet_cat", "coffee_cat", "shrodinger_cat", "copy_cat", "kirby_cat"],
        final_deck=["Chill Cat", "CopyCat (DJ Cat)", "Kirby (Party Cat)", "Schrödinger’s cat", "quiet_cat"],
        days=[{"day_num": 2, "cats_bought": ["CopyCat (DJ Cat)", "Schrödinger’s cat", "quiet_cat"]}],
    )

    # Run 2: Preset 0 with EMPTY shop_cats -> falls back to PRESET_SHOP_CATS[0] (13 cats incl. Popcorn Cat & Party Cat)
    _create_run(
        client, tok, scenario_id=0, status="won", days_played=16,
        shop_cats=[],
        final_deck=["Chill Cat", "Fortune Cat", "Party Cat"],
    )

    # Run 3: Custom scenario with EMPTY shop_cats & valid scenario_code -> decodes bitmask!
    # Bit 0 = chef_cat ("Chef Cat"), Bit 1 = fortune_cat ("Fortune Cat") -> bitmask = 3 -> code "3"
    _create_run(
        client, tok, scenario_id=6, scenario_code="3", is_random=False, status="lost", days_played=25,
        shop_cats=[],
        final_deck=["Chill Cat", "Chef Cat"],
    )

    cs = client.get("/v1/players/me/cat-stats", headers={"X-Player-Token": tok}).json()
    by_name = {c["name"]: c for c in cs["cats"]}

    assert by_name["Sshhh Cat"]["runs_offered"] == 2  # Run 1 (quiet_cat) + Run 2 (preset 0 fallback)
    assert by_name["Sshhh Cat"]["runs_picked"] == 1
    assert by_name["CopyCat"]["runs_picked"] == 1
    assert by_name["Kirby Cat"]["runs_picked"] == 1
    assert by_name["Schrödinger's cat"]["runs_picked"] == 1
    assert by_name["Barista Cat"]["runs_offered"] == 1
    assert by_name["Popcorn Cat"]["runs_offered"] == 1  # From preset 0 fallback!
    assert by_name["Chef Cat"]["by_scenario"]["custom"]["runs_offered"] == 1  # Decoded from bitmask "3"!
    assert by_name["Fortune Cat"]["by_scenario"]["custom"]["runs_offered"] == 1
    assert by_name["Fortune Cat"]["by_scenario"]["custom"]["runs_picked"] == 0


def test_cat_stats_exact_estimated_mixed_negative_impact_and_summons(client: TestClient) -> None:
    p = _register(client, display_name="ImpactCat")
    tok = p["token"]

    # Run 1: EXACT impact via summary_data (with negative pop/cash, omitted 0-impact cat, and Pokemon summon)
    _create_run(
        client, tok, scenario_id=3, status="won", days_played=15,
        shop_cats=["Princess Donut", "Pirate Cat", "Sshhh Cat", "PokeMaster Cat", "Fortune Cat"],
        final_deck=[
            "Chill Cat", "Chill Cat", "Roomba Cat", "Fat Cat",
            "Princess Donut", "Princess Donut",
            "Pirate Cat",
            "Sshhh Cat",
            "PokeMaster Cat",
            "Fortune Cat",
        ],
        days=[
            {"day_num": 6, "cats_bought": ["Fortune Cat", "Princess Donut"]},
            {"day_num": 8, "cats_bought": ["Princess Donut", "Pirate Cat", "Sshhh Cat", "PokeMaster Cat"]},
        ],
        summary_data={
            "cat_pop_totals": {
                "Princess Donut": 28,
                "Pirate Cat": -9,
                "Fortune Cat": 0,
                "Pikachu Cat": 0,
            },
            "cat_cash_totals": {
                "Princess Donut": -12,
                "Pirate Cat": 15,
                "Fortune Cat": 30,
                "Pikachu Cat": 9,
            },
            "pop_mvp": {"name": "Princess Donut", "value": 28, "copies": 2},
            "cash_mvp": {"name": "Fortune Cat", "value": 30, "copies": 1},
        },
    )

    # Run 2: HISTORICAL ESTIMATED impact via day_end + open_door + use_ability events (NO cat_pop_totals!)
    # Day 1: tower=6, board has 6 cats (full -> Clown +5 pop, -1 cash), noise=1 -> DJ +2 cash,
    # Popcorn +1 base + 2 Chill = +3 pop, Stretch 0 empty -> +1 pop, Fortune +3 cash.
    # Day 2: busted day, salvaged_cat = Fortune Cat (+3 cash) -> total Fortune Cat cash est = 6.
    # pop_mvp overrides Clown Cat to exact 20!
    _create_run(
        client, tok, scenario_id=0, status="won", days_played=10,
        shop_cats=["Fortune Cat", "DJ Cat", "Popcorn Cat", "Clown Cat", "Stretch Cat"],
        final_deck=[
            "Chill Cat", "Chill Cat", "Roomba Cat",
            "Fortune Cat", "DJ Cat", "Popcorn Cat", "Clown Cat", "Stretch Cat",
        ],
        days=[
            {"day_num": 1, "starting_tower_size": 6, "cats_bought": ["Fortune Cat", "DJ Cat"]},
            {"day_num": 2, "starting_tower_size": 6, "busted": True, "bust_reason": "noise"},
        ],
        events=[
            {
                "seq": 1, "day_num": 1, "phase": "house", "action_type": "day_end",
                "payload": {
                    "outcome": "scored",
                    "pop_earned": 14,
                    "cash_earned": 4,
                    "noise": 1,
                    "cats_inside": ["Chill Cat", "Chill Cat", "Roomba Cat", "DJ Cat", "Popcorn Cat", "Clown Cat"],
                },
            },
            {
                "seq": 2, "day_num": 2, "phase": "house", "action_type": "day_end",
                "payload": {
                    "outcome": "bust_noise",
                    "pop_earned": 0,
                    "cash_earned": 3,
                    "noise": 3,
                    "cats_inside": ["Roomba Cat", "Fortune Cat"],
                    "salvaged_cat": "Fortune Cat",
                },
            },
            {
                "seq": 3, "day_num": 3, "phase": "house", "action_type": "day_end",
                "payload": {
                    "outcome": "won",
                    "pop_earned": 5,
                    "cash_earned": 3,
                    "noise": 0,
                    "cats_inside": ["Fortune Cat", "Stretch Cat"],
                },
            },
        ],
        summary_data={
            "pop_mvp": {"name": "Clown Cat", "value": 20, "copies": 1},
        },
    )

    # Run 3: Legacy run with NO totals and NO day_end events -> must have impact_source == "none"
    _create_run(
        client, tok, scenario_id=0, status="lost", days_played=25,
        shop_cats=["Chef Cat"],
        final_deck=["Chill Cat", "Chef Cat"],
    )

    cs = client.get("/v1/players/me/cat-stats", headers={"X-Player-Token": tok}).json()
    assert cs["runs_with_exact_impact"] == 1
    assert cs["runs_with_estimated_impact"] == 1

    by_name = {c["name"]: c for c in cs["cats"]}

    # Princess Donut (exact, 2 copies, negative cash!)
    pd = by_name["Princess Donut"]
    assert pd["impact_source"] == "exact"
    assert pd["avg_pop_per_copy"] == 14.0
    assert pd["avg_cash_per_copy"] == -6.0
    assert pd["pop_mvp_count"] == 1
    # Owned from day 6 to day 15 -> 10 days, 2 copies -> 20 copy-days -> 28/20 = 1.4, -12/20 = -0.6
    assert pd["avg_pop_per_copy_per_day"] == 1.4
    assert pd["avg_cash_per_copy_per_day"] == -0.6

    # Pirate Cat (exact, negative pop, positive cash)
    pir = by_name["Pirate Cat"]
    assert pir["avg_pop_per_copy"] == -9.0
    assert pir["avg_cash_per_copy"] == 15.0

    # Sshhh Cat (exact, missing key in dict -> 0.0, NOT None!)
    sshhh = by_name["Sshhh Cat"]
    assert sshhh["impact_source"] == "exact"
    assert sshhh["avg_pop_per_copy"] == 0.0
    assert sshhh["avg_cash_per_copy"] == 0.0

    # Fortune Cat (MIXED: Run 1 exact 30 cash / 1 copy + Run 2 estimated 6 cash / 1 copy = 18.0 avg cash/copy!)
    fc = by_name["Fortune Cat"]
    assert fc["impact_source"] == "mixed"
    assert fc["exact_impact_runs"] == 1
    assert fc["estimated_impact_runs"] == 1
    assert fc["impact_runs"] == 2
    assert fc["avg_cash_per_copy"] == 18.0
    assert fc["cash_mvp_count"] == 1

    # Estimated cats from Run 2
    assert by_name["DJ Cat"]["impact_source"] == "estimated"
    assert by_name["DJ Cat"]["avg_cash_per_copy"] == 2.0  # noise=1 -> +2 cash
    assert by_name["Popcorn Cat"]["avg_pop_per_copy"] == 3.0  # base 1 + 2 Chill Cats
    assert by_name["Clown Cat"]["avg_pop_per_copy"] == 20.0  # overridden by pop_mvp!
    assert by_name["Clown Cat"]["avg_cash_per_copy"] == -1.0  # base -1 cash
    # Stretch Cat scored on day 3 with tower=6 carried forward from day 2; 2 cats -> 1 + (6 - 2) = 5.0
    assert by_name["Stretch Cat"]["avg_pop_per_copy"] == 5.0

    # Chef Cat only in legacy Run 3 with no events/totals -> impact_source == "none"
    assert by_name["Chef Cat"]["impact_source"] == "none"
    assert by_name["Chef Cat"]["avg_pop_per_copy"] is None
    assert by_name["Chef Cat"]["avg_cash_per_copy"] is None

    # Scored Pokemon summon appears; unscored summons do not
    assert "Pikachu Cat" in by_name
    assert by_name["Pikachu Cat"]["category"] == "summon"
    assert by_name["Pikachu Cat"]["avg_cash_per_copy"] == 9.0
    assert "Eevee Cat" not in by_name

    # Top impact spotlights never showcase negative-average cats
    for item in cs["spotlights"]["top_pop_impact"]:
        assert item["avg_pop_per_copy"] > 0
    for item in cs["spotlights"]["top_cash_impact"]:
        assert item["avg_cash_per_copy"] > 0


def test_cat_stats_win_rate_delta_synergies_openers_and_honors(client: TestClient) -> None:
    p = _register(client, display_name="HonorCat")
    tok = p["token"]
    shop = ["DJ Cat", "Rave Cat", "Chef Cat", "Police Cat", "Party Cat"]

    # 4 completed runs:
    # - DJ Cat + Rave Cat drafted together in Runs 1 & 2 (both WON -> 100% WR with, 0% WR without -> +1.0 delta!)
    # - Chef Cat drafted in Runs 3 & 4 (both LOST -> 0% WR with, 100% WR without -> -1.0 delta, pick_rate=0.5 >= 0.35 -> trap_cat!)
    # - DJ Cat bought on Day 1 in Runs 1 & 2 -> signature_opener!
    # - Chef Cat undone twice across 3 buys -> buyers_remorse!
    for idx in range(2):
        _create_run(
            client, tok, scenario_id=1, status="won", days_played=16 + idx, shop_cats=shop,
            final_deck=["Chill Cat", "Roomba Cat", "DJ Cat", "Rave Cat", "Police Cat", "Party Cat"],
            days=[{"day_num": 1, "cats_bought": ["DJ Cat", "Rave Cat"]}, {"day_num": 4, "cats_bought": ["Police Cat"]}],
            events=[
                {"seq": 1, "day_num": 1, "phase": "shop", "action_type": "buy_cat", "payload": {"cat": "Chef Cat", "cost": 5}},
                {"seq": 2, "day_num": 1, "phase": "shop", "action_type": "undo_purchase", "payload": {"undone_type": "cat", "label": "Chef Cat", "refund": 5}},
                {"seq": 3, "day_num": 2, "phase": "house", "action_type": "use_ability", "payload": {"source_cat": "Police Cat", "ability": "BOOT", "target_cat": "Roomba Cat"}},
                {"seq": 4, "day_num": 3, "phase": "house", "action_type": "kick_peeked", "payload": {"cat": "Roomba Cat"}},
                {"seq": 5, "day_num": 4, "phase": "house", "action_type": "open_door", "payload": {"cat": "Roomba Cat", "noise_before": 2, "noise_after": 3, "cats_inside": 3, "tower_size": 5}},
            ],
        )

    for idx in range(2):
        _create_run(
            client, tok, scenario_id=1, status="lost", days_played=25, shop_cats=shop,
            final_deck=["Chill Cat", "Roomba Cat", "Chef Cat"],
            days=[{"day_num": 5, "cats_bought": ["Chef Cat"]}],
            events=[
                {"seq": 1, "day_num": 5, "phase": "shop", "action_type": "buy_cat", "payload": {"cat": "Chef Cat", "cost": 5}},
            ],
            summary_data={
                "cat_ability_uses": {"Police Cat": 3},
                "cat_boot_counts": {"Roomba Cat": 2},
                "cat_bust_counts": {"Roomba Cat": 1},
            },
        )

    cs = client.get("/v1/players/me/cat-stats", headers={"X-Player-Token": tok}).json()
    sp = cs["spotlights"]

    assert sp["biggest_carry"] is not None
    assert sp["biggest_carry"]["name"] in {"DJ Cat", "Rave Cat", "Police Cat", "Party Cat"}
    assert sp["biggest_carry"]["win_rate_delta"] == 1.0

    assert sp["trap_cat"] is not None
    assert sp["trap_cat"]["name"] == "Chef Cat"
    assert sp["trap_cat"]["win_rate_delta"] == -1.0
    assert sp["trap_cat"]["pick_rate"] == 0.5

    assert sp["signature_opener"] is not None
    assert sp["signature_opener"]["name"] in {"DJ Cat", "Rave Cat"}
    assert sp["signature_opener"]["opener_picks"] == 2
    assert sp["signature_opener"]["avg_first_buy_day"] == 1.0

    # Honors: combines historical RunEvent fallback (Runs 1-2) + summary_data maps (Runs 3-4)
    assert sp["most_activated"]["name"] == "Police Cat"
    assert sp["most_activated"]["ability_uses"] == 2 + 6  # 1+1 from events + 3+3 from summary_data
    assert sp["most_kicked"]["name"] == "Roomba Cat"
    assert sp["most_kicked"]["kicks_or_boots"] == 4 + 4  # (1 boot + 1 kick)*2 + (2+2)
    assert sp["biggest_bust_culprit"]["name"] == "Roomba Cat"
    assert sp["biggest_bust_culprit"]["bust_triggers"] == 2 + 2

    # Buyer's remorse: Chef Cat undone 2 times out of 4 buy_cat clicks (0.5)
    assert sp["buyers_remorse"] is not None
    assert sp["buyers_remorse"]["name"] == "Chef Cat"
    assert sp["buyers_remorse"]["undo_count"] == 2
    assert sp["buyers_remorse"]["buy_count"] == 4
    assert sp["buyers_remorse"]["undo_rate"] == 0.5

    # Synergy pairs: DJ Cat + Rave Cat co-occurred in 2 winning runs
    pairs = {(x["cat_a"], x["cat_b"]): x for x in cs["synergy_pairs"]}
    assert ("DJ Cat", "Rave Cat") in pairs
    assert pairs[("DJ Cat", "Rave Cat")]["runs"] == 2
    assert pairs[("DJ Cat", "Rave Cat")]["wins"] == 2
    assert pairs[("DJ Cat", "Rave Cat")]["win_rate"] == 1.0


def test_public_player_stats_cat_stats_privacy_html_and_64kb_summary(client: TestClient) -> None:
    p = _register(client, display_name="PublicStatCat", cat_name="Biscuit")
    tok = p["token"]

    # Also test summary_data between 32KB and 64KB is accepted and persisted
    big_padding = "x" * 36000
    _create_run(
        client, tok, scenario_id=0, status="won", days_played=18,
        shop_cats=["Fortune Cat", "Chef Cat", "Party Cat"],
        final_deck=["Chill Cat", "Fortune Cat", "Party Cat"],
        days=[{"day_num": 2, "cats_bought": ["Fortune Cat"]}],
        summary_data={
            "cat_pop_totals": {"Chill Cat": 10, "Fortune Cat": 0, "Party Cat": 0},
            "cat_cash_totals": {"Fortune Cat": 24},
            "extra_blob": big_padding,
        },
    )

    me_cs = client.get("/v1/players/me/cat-stats", headers={"X-Player-Token": tok}).json()
    pub_res = client.get("/v1/stats/players/PublicStatCat")
    assert pub_res.status_code == 200, pub_res.text
    pub_data = pub_res.json()

    assert "cat_stats" in pub_data
    assert pub_data["cat_stats"] == me_cs
    assert pub_data["cat_stats"]["runs_with_exact_impact"] == 1  # Confirms >32KB summary_data persisted!

    # Strict privacy check: player_id & recovery_code never appear anywhere in public JSON
    raw_json = json.dumps(pub_data)
    assert p["recovery_code"] not in raw_json
    assert "recovery_code" not in raw_json
    assert "player_id" not in raw_json

    # Public HTML page renders Cat Analytics UI hooks
    html_res = client.get("/stats/PublicStatCat")
    assert html_res.status_code == 200
    assert "catAnalyticsCard" in html_res.text
    assert "catScenarioSelect" in html_res.text
    assert "catSpotlightsMount" in html_res.text
    assert "catStatsTableBody" in html_res.text
    assert "mountCatAnalytics" in html_res.text


def test_cat_stats_estimation_edge_cases_regression(client: TestClient) -> None:
    """Regression coverage for Schrödinger falsy-zero, Librarian silence, CopyCat DBZ, SCORE_CAT transforms, tower carry-forward, and empty day_end."""
    p = _register(client, display_name="EdgeEstimator")
    tok = p["token"]

    # Run 1: Historical event estimation covering:
    # - Day 1 (tower=5, +2 tower_upgrades -> Day 2 tower=7):
    #   * Sshhh Cat (-1) -> Schrödinger enters with noise_before=-1, noise_after=0 (falsy zero!) -> noisy +4 Cash!
    #   * Librarian Cat x2 on board; 1 casts SILENCE_CATS with pop_penalty=1; later Roomba enters -> day_end.noise=0 with 1 canceler (Sshhh) => pos_noise = 0 + 1 = 1!
    #   * DJ Cat sees pos_noise=1 => +2 Cash. Librarian x2 scores 2 + 2 - 1 = 3 Pop (1.5/copy)!
    # - Day 2 (no RunDay row -> carries tower=7!):
    #   * DBZ Cat enters 3 times (seq 10-12 -> +3 Pop).
    #   * CopyCat uses COPY_CAT on DBZ Cat -> CopyCat gets base 3 + 1 permanent = 4 Pop (NOT 3 + 3 = 6)!
    #   * Kirby (DBZ Cat) inherits DBZ stack -> +3 Pop.
    #   * Photographer Cat uses SCORE_CAT on "Kirby (Princess Donut)" -> +7 Pop, -$3 Cash credited to Kirby Cat!
    #   * Stretch Cat on 4-cat board with tower=7 -> 1 + (7 - 4) = 4 Pop.
    # - Day 3: CopyCat on board without copying DBZ still keeps +1 permanent Pop -> 3 + 1 = 4 Pop (total CopyCat = 8 Pop!).
    _create_run(
        client, tok, scenario_id=2, status="won", days_played=12,
        shop_cats=[
            "Schrödinger's cat", "Librarian Cat", "DJ Cat", "Sshhh Cat",
            "DBZ Cat", "CopyCat", "Kirby Cat", "Photographer Cat", "Stretch Cat",
        ],
        final_deck=[
            "Chill Cat", "Roomba Cat",
            "Schrödinger's cat", "Librarian Cat", "Librarian Cat", "DJ Cat", "Sshhh Cat",
            "DBZ Cat", "CopyCat", "Kirby Cat", "Photographer Cat", "Stretch Cat",
        ],
        days=[
            {"day_num": 1, "starting_tower_size": 5, "tower_upgrades": 2, "cats_bought": ["DBZ Cat", "CopyCat", "Kirby Cat"]},
        ],
        events=[
            {"seq": 1, "day_num": 1, "phase": "house", "action_type": "open_door", "payload": {"cat": "Sshhh Cat", "noise_before": 0, "noise_after": -1, "tower_size": 5}},
            {"seq": 2, "day_num": 1, "phase": "house", "action_type": "open_door", "payload": {"cat": "Schrödinger's cat", "noise_before": -1, "noise_after": 0, "tower_size": 5}},
            {"seq": 3, "day_num": 1, "phase": "house", "action_type": "use_ability", "payload": {"source_cat": "Librarian Cat", "ability": "SILENCE_CATS", "silenced_count": 1, "pop_penalty": 1}},
            {"seq": 4, "day_num": 1, "phase": "house", "action_type": "day_end", "payload": {
                "outcome": "scored", "noise": 0,
                "cats_inside": ["Sshhh Cat", "Schrödinger's cat", "Librarian Cat", "Librarian Cat", "DJ Cat", "Roomba Cat"],
            }},
            {"seq": 10, "day_num": 2, "phase": "house", "action_type": "open_door", "payload": {"cat": "DBZ Cat"}},
            {"seq": 11, "day_num": 2, "phase": "house", "action_type": "open_door", "payload": {"cat": "DBZ Cat"}},
            {"seq": 12, "day_num": 2, "phase": "house", "action_type": "open_door", "payload": {"cat": "DBZ Cat"}},
            {"seq": 13, "day_num": 2, "phase": "house", "action_type": "use_ability", "payload": {"source_cat": "CopyCat", "ability": "COPY_CAT", "target_cat": "DBZ Cat"}},
            {"seq": 14, "day_num": 2, "phase": "house", "action_type": "use_ability", "payload": {"source_cat": "Photographer Cat", "ability": "SCORE_CAT", "target_cat": "Kirby (Princess Donut)"}},
            {"seq": 15, "day_num": 2, "phase": "house", "action_type": "day_end", "payload": {
                "outcome": "scored", "noise": 0,
                "cats_inside": ["DBZ Cat", "CopyCat (DBZ Cat)", "Kirby (DBZ Cat)", "Stretch Cat"],
            }},
            {"seq": 20, "day_num": 3, "phase": "house", "action_type": "day_end", "payload": {
                "outcome": "won", "noise": 0,
                "cats_inside": ["CopyCat"],
            }},
        ],
    )

    # Run 2: Empty day_end (cats_inside: [], no salvage/extra score) -> MUST NOT poison averages with 0.0!
    _create_run(
        client, tok, scenario_id=2, status="lost", days_played=25,
        shop_cats=["Chef Cat"],
        final_deck=["Chill Cat", "Chef Cat"],
        events=[
            {"seq": 1, "day_num": 1, "phase": "house", "action_type": "day_end", "payload": {"outcome": "scored", "cats_inside": []}},
        ],
    )

    cs = client.get("/v1/players/me/cat-stats", headers={"X-Player-Token": tok}).json()
    assert cs["runs_with_estimated_impact"] == 1  # Run 2 empty day_end ignored!
    by_name = {c["name"]: c for c in cs["cats"]}

    # 1. Schrödinger falsy-zero roll classified as noisy +4 Cash, 0 Pop
    assert by_name["Schrödinger's cat"]["avg_cash_per_copy"] == 4.0
    assert by_name["Schrödinger's cat"]["avg_pop_per_copy"] == 0.0

    # 2. Librarian silence: DJ still gets +2 Cash from post-silence noise (0 + 1 canceler = 1);
    #    2 Librarians with 1 cast (pop_penalty=1) -> (2 + 2 - 1) / 2 = 1.5 Pop/copy
    assert by_name["DJ Cat"]["avg_cash_per_copy"] == 2.0
    assert by_name["Librarian Cat"]["avg_pop_per_copy"] == 1.5

    # 3. CopyCat (DBZ Cat) gets +1 permanent Pop (4 on Day 2 + 4 on Day 3 = 8.0), NOT DBZ's full 3-stack!
    assert by_name["DBZ Cat"]["avg_pop_per_copy"] == 3.0
    assert by_name["CopyCat"]["avg_pop_per_copy"] == 8.0

    # 4. Kirby Cat got SCORE_CAT("Kirby (Princess Donut)") -> (+7 Pop, -$3 Cash) PLUS Kirby (DBZ Cat) (+3 Pop) = +10 Pop, -$3 Cash!
    assert by_name["Kirby Cat"]["avg_pop_per_copy"] == 10.0
    assert by_name["Kirby Cat"]["avg_cash_per_copy"] == -3.0

    # 5. Tower carried forward (5 + 2 upgrades = 7) -> Stretch Cat on 4-cat board = 1 + (7 - 4) = 4.0
    assert by_name["Stretch Cat"]["avg_pop_per_copy"] == 4.0

    # 6. Empty day_end in Run 2 does NOT mark Chef Cat as estimated 0.0
    assert by_name["Chef Cat"]["impact_source"] == "none"
    assert by_name["Chef Cat"]["avg_pop_per_copy"] is None


def test_cat_stats_thresholds_base_cat_untrusted_keys_and_shop_only_events(client: TestClient) -> None:
    """Regression coverage for independent Pop/Cash spotlight thresholds, base_cat alias, untrusted honor keys, and split event queries."""
    from app.services.cat_stats import canonicalize_cat_name

    assert canonicalize_cat_name("base_cat") == "BaseCat"
    assert canonicalize_cat_name("BaseCat") == "BaseCat"
    assert canonicalize_cat_name("base cat") == "BaseCat"

    p = _register(client, display_name="ThresholdCat")
    tok = p["token"]

    # 2 exact runs with 3 Pop-only cats (Chef Cat, Popcorn Cat, Stretch Cat -> cash <= 0)
    # and 1 run with Fortune Cat (positive Cash = +30) -> independent Cash threshold must NOT blank out top_cash_impact!
    for idx in range(2):
        _create_run(
            client, tok, scenario_id=0, status="won", days_played=16,
            shop_cats=["Chef Cat", "Popcorn Cat", "Stretch Cat", "Fortune Cat", "base_cat"],
            final_deck=["Chill Cat", "Chef Cat", "Popcorn Cat", "Stretch Cat", "base_cat"] + (["Fortune Cat"] if idx == 0 else []),
            days=[{"day_num": 1, "cats_bought": ["Chef Cat"]}],
            events=[
                {"seq": 1, "day_num": 1, "phase": "shop", "action_type": "buy_cat", "payload": {"cat": "Chef Cat"}},
                {"seq": 2, "day_num": 1, "phase": "shop", "action_type": "undo_purchase", "payload": {"undone_type": "cat", "label": "Chef Cat"}},
            ],
            summary_data={
                "cat_pop_totals": {"Chef Cat": 20, "Popcorn Cat": 16, "Stretch Cat": 12},
                "cat_cash_totals": {"Chef Cat": -4, "Popcorn Cat": 0, "Stretch Cat": 0, "Fortune Cat": 30 if idx == 0 else 0},
                "cat_ability_uses": {"Police Cat": 2, "InjectedFakeCat": 999},
                "cat_boot_counts": {"Roomba Cat": 1, "InjectedFakeCat": 999},
                "cat_bust_counts": {"Roomba Cat": 1, "InjectedFakeCat": 999},
            },
        )

    cs = client.get("/v1/players/me/cat-stats", headers={"X-Player-Token": tok}).json()
    names = {c["name"] for c in cs["cats"]}

    # BaseCat / base_cat and untrusted summary_data keys must NEVER enter cats[] or spotlights
    assert "BaseCat" not in names
    assert "Base Cat" not in names
    assert "InjectedFakeCat" not in names
    assert cs["spotlights"]["most_activated"]["name"] == "Police Cat"
    assert cs["spotlights"]["most_kicked"]["name"] == "Roomba Cat"
    assert cs["spotlights"]["biggest_bust_culprit"]["name"] == "Roomba Cat"

    # Independent Cash spotlight threshold finds Fortune Cat (impact_runs=1) even though 3 Pop cats have impact_runs=2!
    assert [x["name"] for x in cs["spotlights"]["top_cash_impact"]] == ["Fortune Cat"]
    assert len(cs["spotlights"]["top_pop_impact"]) == 3

    # Exact-summary runs still loaded shop-only events (buy_cat/undo_purchase) for Buyer's Remorse!
    assert cs["spotlights"]["buyers_remorse"] is not None
    assert cs["spotlights"]["buyers_remorse"]["name"] == "Chef Cat"
    assert cs["spotlights"]["buyers_remorse"]["undo_count"] == 2

