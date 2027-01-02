from __future__ import annotations

import html as html_lib
import json
import re
import uuid
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple
from urllib.parse import quote

from fastapi import APIRouter, Depends, HTTPException, Request, status
from fastapi.responses import FileResponse, HTMLResponse
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth import rate_limit
from app.db import get_db
from app.models import Player, Run, RunDay, RunEvent
from app.routers.stats import BADGE_BY_ID, BADGE_ORDER, SCENARIO_DIFFICULTY, STAR_MASTERY_MAX_DAYS
from app.schemas import CUSTOM_SCENARIO_ID, MAX_DAYS, SCENARIO_NAMES, sanitize_wall_color

router = APIRouter(tags=["run_summary"])

APP_DIR = Path(__file__).resolve().parent.parent
TEMPLATES_DIR = APP_DIR / "templates"
STATIC_DIR = APP_DIR / "static"
ICONS_DIR = STATIC_DIR / "icons"
ICON_FILENAME_RE = re.compile(r"^[a-z0-9_]+\.png$")


def _load_cat_catalog() -> Tuple[Dict[str, Dict[str, Any]], Dict[str, Dict[str, Any]]]:
    path = STATIC_DIR / "cat_catalog.json"
    if not path.exists():
        return {}, {}
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        return {}, {}
    by_name: Dict[str, Dict[str, Any]] = {}
    by_lower: Dict[str, Dict[str, Any]] = {}
    if isinstance(raw, dict):
        for cname, info in raw.items():
            if not isinstance(info, dict):
                continue
            icon_file = str(info.get("icon", "")).strip()
            entry = {
                "name": str(info.get("name", cname)),
                "key": str(info.get("key", "")),
                "icon_url": f"/v1/assets/icons/{icon_file}" if icon_file else "",
                "cost": int(info.get("cost", 0)),
                "popularity": int(info.get("popularity", 0)),
                "cash": int(info.get("cash", 0)),
                "trouble": int(info.get("trouble", 0)),
                "star": bool(info.get("star", False)),
                "description": str(info.get("description", "")),
            }
            by_name[entry["name"]] = entry
            by_lower[entry["name"].lower()] = entry
            if entry["key"]:
                by_lower[entry["key"].lower()] = entry
    return by_name, by_lower


_CAT_BY_NAME, _CAT_BY_LOWER = _load_cat_catalog()

_BADGE_FALLBACK_CATS: Dict[str, str] = {
    "mew_miracle": "Mew Cat",
    "buzzer_beater": "Party Cat",
    "so_close": "Party Cat",
    "jenga_master": "King Cat",
    "shook_too_hard": "Maracas Cat",
    "what_are_the_odds": "Roomba Cat",
    "that_escalated_quickly": "King Cat",
    "bamboozled": "Roomba Cat",
    "star_studded": "Party Cat",
    "debt_collector": "Thief Cat",
    "debt_spiral": "Chef Cat",
    "over_9000": "DBZ Cat",
    "quantum_cursed": "Schrödinger's cat",
    "quantum_blessed": "Schrödinger's cat",
    "identity_crisis": "CopyCat",
    "overcaffeinated": "Barista Cat",
    "paparazzi": "Photographer Cat",
    "hangriest_cat": "Hangry Cat",
    "spawn_camper": "Vampire Cat",
    "know_when_to_hold_em": "Gambler Cat",
    "know_when_to_fold_em": "Gambler Cat",
    "bustin_feel_good": "Ghostbuster Cat",
    "scaredy_cat": "",
    "speedrunner": "Cowboy Cat",
    "bouncer": "Roomba Cat",
    "cat_hoarder": "CatJam",
    "bust_magnet": "Roomba Cat",
    "fastest_in_west": "Cowboy Cat",
}

_BADGE_CUSTOM_ICONS: Dict[str, str] = {
    "scaredy_cat": "/v1/assets/icons/meow_sweats2.png",
    "hangriest_cat": "/v1/assets/icons/hangry_cat.png",
    "spawn_camper": "/v1/assets/icons/vampire_cat.png",
    "know_when_to_hold_em": "/v1/assets/icons/gambler_cat.png",
    "know_when_to_fold_em": "/v1/assets/icons/gambler_cat.png",
}

_CHALLENGE_RANK_ORDER: Dict[str, int] = {
    "random_streak_10": 0,
    "random_streak_5": 1,
    "fastest_in_west": 2,
    "untouchable": 3,
    "ultimate_meowist": 4,
    "tiny_house": 5,
    "minimalist": 6,
    "random_win_1": 7,
}


def _badge_rank_key(bid: str) -> Tuple[int, int, str]:
    clean = (bid or "").strip().lower()
    meta = BADGE_BY_ID.get(clean)
    is_challenge = bool(meta and meta.get("tier") == "challenge")
    if is_challenge:
        return (0, _CHALLENGE_RANK_ORDER.get(clean, 500 + BADGE_ORDER.get(clean, 999)), clean)
    return (1, BADGE_ORDER.get(clean, 999), clean)


def _canonical_cat_name(raw_name: str) -> str:
    clean = (raw_name or "").strip()
    if clean.startswith("CopyCat ("):
        return "CopyCat"
    if clean.startswith("Kirby ("):
        return "Kirby Cat"
    return clean


def _lookup_cat_meta(raw_name: str) -> Optional[Dict[str, Any]]:
    canon = _canonical_cat_name(raw_name)
    if not canon:
        return None
    if canon in _CAT_BY_NAME:
        return _CAT_BY_NAME[canon]
    lower = canon.lower()
    if lower in _CAT_BY_LOWER:
        return _CAT_BY_LOWER[lower]
    # Curly vs straight apostrophe fallback (e.g. Schrödinger's cat)
    alt = lower.replace("’", "'")
    if alt in _CAT_BY_LOWER:
        return _CAT_BY_LOWER[alt]
    return None


def _strip_bbcode(text: str) -> str:
    if not text:
        return ""
    return re.sub(r"\[/?[^\]]+\]", "", text).strip()


def _format_duration(seconds: int) -> str:
    clamped = max(0, int(seconds or 0))
    return f"{clamped // 60}:{clamped % 60:02d}"


def _ensure_aware(dt: Optional[datetime]) -> Optional[datetime]:
    if dt is None:
        return None
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt


def resolve_public_run(db: Session, run_key: str) -> Optional[Run]:
    key = (run_key or "").strip()
    if not key:
        return None
    run = db.scalar(select(Run).where(Run.share_id == key.lower()).limit(1))
    if run is None:
        try:
            parsed_uuid = uuid.UUID(key)
        except ValueError:
            return None
        run = db.get(Run, parsed_uuid)
    if run is None or run.hidden:
        return None
    return run


def _build_cat_ref(raw_name: str, catalog_subset: Dict[str, Dict[str, Any]]) -> Dict[str, Any]:
    canon = _canonical_cat_name(raw_name)
    meta = _lookup_cat_meta(canon)
    if meta is not None:
        catalog_subset[meta["name"]] = meta
        return {
            "name": meta["name"],
            "icon_url": meta["icon_url"],
            "star": meta["star"],
        }
    return {
        "name": canon or raw_name,
        "icon_url": "",
        "star": False,
    }


def _enrich_highlight_item(raw: Dict[str, Any], catalog_subset: Dict[str, Dict[str, Any]]) -> Dict[str, Any]:
    bid = str(raw.get("id", "")).strip().lower()
    cat_name = _canonical_cat_name(str(raw.get("cat_name", "")))
    if not cat_name:
        cat_name = _BADGE_FALLBACK_CATS.get(bid, "")
    cat_meta = _lookup_cat_meta(cat_name) if cat_name else None
    if cat_meta is not None:
        catalog_subset[cat_meta["name"]] = cat_meta
    icon_url = cat_meta["icon_url"] if cat_meta else _BADGE_CUSTOM_ICONS.get(bid, "")
    return {
        "id": str(raw.get("id", "")),
        "kind": str(raw.get("kind", "stat")),
        "tier": str(raw.get("tier", "")),
        "title": str(raw.get("title", "")),
        "name": str(raw.get("name", "")),
        "subtitle": str(raw.get("subtitle", "")),
        "detail": str(raw.get("detail", "")),
        "badge_text": str(raw.get("badge_text", "★")),
        "accent": str(raw.get("accent", "amber")),
        "cat_name": cat_meta["name"] if cat_meta else cat_name,
        "icon_url": icon_url,
        "tooltip": _strip_bbcode(str(raw.get("tooltip", ""))),
    }


def _synthesize_badge_highlight(
    bid: str,
    run: Run,
    summary_raw: Dict[str, Any],
    catalog_subset: Dict[str, Dict[str, Any]],
) -> Optional[Dict[str, Any]]:
    clean = (bid or "").strip().lower()
    meta = BADGE_BY_ID.get(clean)
    if meta is None:
        return None

    days_played = int(run.days_played or 0)
    days_failed = int(run.days_failed or 0)
    tower_size = int(run.final_tower_size or 0)
    deck_size = len(run.final_deck or [])
    winning_stars = int(summary_raw.get("winning_stars", 0) or 0)
    best_risky = int(summary_raw.get("best_risky_streak", 0) or 0)
    risky_att = int(summary_raw.get("risky_draws_attempted", 0) or 0)
    risky_surv = int(summary_raw.get("risky_draws_survived", 0) or 0)

    subtitle = meta["description"]
    detail = meta["badge_text"]
    badge_text = meta["badge_text"]
    tooltip = f"{meta['name']}\n{meta['description']}"
    cat_name_override = ""

    if clean == "fastest_in_west" and days_played > 0:
        subtitle = f"Cleared in just {days_played} days!"
        detail = f"{days_played} days"
        badge_text = f"{days_played}d"
        tooltip = f"{meta['name']}\nWon the scenario in {days_played} days (15 days or fewer)."
    elif clean == "speedrunner" and days_played > 0:
        subtitle = f"Cleared in {days_played} days!"
        detail = f"{days_played} days"
        badge_text = f"{days_played}d"
        tooltip = f"{meta['name']}\nWon the scenario in {days_played} days (20 days or fewer)."
    elif clean == "untouchable":
        subtitle = "Zero busts all run!"
        detail = "0 busts"
    elif clean == "ultimate_meowist" and tower_size > 0 and deck_size > 0:
        subtitle = f"Won with {tower_size} slots & {deck_size} cats!"
        detail = f"{tower_size}s · {deck_size}c"
        tooltip = f"{meta['name']}\nCompleted both Tiny House ({tower_size} tower slots) and Minimalist ({deck_size} cats in deck) in the same winning run!"
    elif clean == "tiny_house" and tower_size > 0:
        subtitle = f"Won with only {tower_size} tower slots!"
        detail = f"{tower_size} slots"
        badge_text = str(tower_size)
        tooltip = f"{meta['name']}\nWon the run with a Cat Tower of only {tower_size} slots (8 slots or fewer)."
    elif clean == "minimalist" and deck_size > 0:
        subtitle = f"Won with just {deck_size} cats in deck!"
        detail = f"{deck_size} cats"
        badge_text = str(deck_size)
        tooltip = f"{meta['name']}\nWon the run with a lean deck of only {deck_size} cats (14 or fewer)."
    elif clean == "cat_hoarder" and deck_size > 0:
        subtitle = f"Finished with {deck_size} cats in deck!"
        detail = f"{deck_size} cats"
        badge_text = str(deck_size)
        tooltip = f"{meta['name']}\nBuilt a huge deck of {deck_size} cats by the end of the run (25+ required)."
    elif clean == "skyscraper" and tower_size > 0:
        subtitle = f"Built a {tower_size}-slot Cat Tower!"
        detail = f"{tower_size} slots"
        badge_text = str(tower_size)
        tooltip = f"{meta['name']}\nUpgraded your Cat Tower to {tower_size} slots (20+ required)."
    elif clean == "bustin_feel_good" and days_failed > 0:
        subtitle = f"Won despite {days_failed} failed days!"
        detail = f"{days_failed} busts"
        badge_text = f"×{days_failed}"
        tooltip = f"{meta['name']}\nWon the run despite failing {days_failed} days to busts or crashes (4+ required)."
    elif clean == "bust_magnet" and days_failed > 0:
        subtitle = f"Woke the top cat {days_failed} times"
        detail = f"{days_failed} busts"
        badge_text = f"×{days_failed}"
        tooltip = f"{meta['name']}\nFailed {days_failed} days across the run from busts or tower crashes (6+ required)."
    elif clean in ("nine_lives", "risk_taker") and best_risky > 0:
        subtitle = f"Survived {best_risky} risky draws in a row!"
        detail = f"{risky_surv}/{risky_att}" if risky_att > 0 else f"{best_risky} streak"
        badge_text = f"{best_risky}×"
        if risky_att > 0:
            tooltip = (
                f"{meta['name']}\nMade {risky_att} risky draw{'s' if risky_att != 1 else ''} at 2/3 Noise "
                f"and survived {risky_surv} of them (best streak: {best_risky} in a row)."
            )
    elif clean == "scaredy_cat":
        subtitle = "Never risked a draw at 2/3 Noise!"
        detail = "0 risky"
    elif clean == "no_buttons":
        subtitle = "Won with 0 active abilities clicked!"
        detail = "0 uses"
    elif clean == "what_are_the_odds":
        subtitle = "First 3 draws of Day 1 were all Roomba Cats!"
        detail = "Day 1 · 3×"
        tooltip = f"{meta['name']}\nDrew 3 Roomba Cats as your very first 3 draws on Day 1 (a 1-in-30 opening!)."
    elif clean == "that_escalated_quickly":
        fcb = int(summary_raw.get("first_cat_busts", 0) or 0)
        cat_name_override = str(summary_raw.get("first_cat_bust_name", "") or "").strip()
        if fcb > 1:
            subtitle = f"Busted on the 1st cat {fcb}×!"
            detail = f"{fcb}×"
            tooltip = f"{meta['name']}\nBusted a day on your very first cat drawn via an extra-cat chain ({fcb} times)."
        else:
            subtitle = "Busted a day on the very first cat!"
            detail = "1st Cat"
            tooltip = f"{meta['name']}\nBusted a day on your very first cat drawn via an extra-cat chain."
    elif clean == "bamboozled":
        subtitle = "First 3 draws were all Roomba Cats!"
        detail = "3× Roomba"
    elif clean == "hangriest_cat":
        hangry_boots = int(summary_raw.get("hangry_boots", 0) or 0)
        if hangry_boots > 25:
            subtitle = f"Hangry Cat booted {hangry_boots} cats!"
            detail = f"{hangry_boots} boots"
            tooltip = f"{meta['name']}\nBooted {hangry_boots} cats with Hangry Cat across the run (over 25 required)."
        else:
            subtitle = "Hangry Cat booted over 25 cats!"
            detail = ">25 boots"
    elif clean == "spawn_camper":
        subtitle = "Turned all 10 starter cats into Spawn!"
        detail = "10/10"
        tooltip = f"{meta['name']}\nTurned all 10 starter cats (4 Chill, 4 Roomba, 2 Fat) into Vampire Spawn."
    elif clean == "know_when_to_hold_em":
        max_cash = int(summary_raw.get("max_single_cat_base_cash", 0) or 0)
        cash_cat = str(summary_raw.get("max_single_cat_base_cash_name", "") or "").strip()
        if max_cash >= 30:
            subtitle = f"{cash_cat or 'A cat'} reached ${max_cash} Cash!"
            detail = f"${max_cash}"
            tooltip = f"{meta['name']}\nGambled {cash_cat or 'a cat'} up to ${max_cash} base Cash ($30+ required)."
        else:
            subtitle = "Gambled a cat up to $30+ Cash!"
            detail = "$30+"
    elif clean == "know_when_to_fold_em":
        g_del = int(summary_raw.get("gamble_cats_deleted", 0) or 0)
        if g_del >= 2:
            subtitle = f"Gambler deleted {g_del} cats from deck!"
            detail = f"{g_del} lost"
            badge_text = f"×{g_del}"
            tooltip = f"{meta['name']}\nRolled a 1 with Gambler Cat and permanently deleted {g_del} cats from your deck (2+ required)."
        else:
            subtitle = "Gambler deleted 2+ cats from deck!"
            detail = "2+ lost"
    elif clean == "buzzer_beater":
        subtitle = "Clutched the win on Day 25!"
        detail = "Day 25"
    elif clean == "star_studded" and winning_stars >= 5:
        subtitle = f"Ended with {winning_stars} Star Cats on tower!"
        detail = f"{winning_stars}★"
        badge_text = f"{winning_stars}★"

    item = _enrich_highlight_item(
        {
            "id": clean,
            "kind": "badge",
            "tier": meta.get("tier", "rare"),
            "title": "CHALLENGE" if meta.get("tier") == "challenge" else "BADGE",
            "name": meta["name"],
            "subtitle": subtitle,
            "detail": detail,
            "badge_text": badge_text,
            "accent": meta["accent"],
            "cat_name": cat_name_override,
            "tooltip": tooltip,
        },
        catalog_subset,
    )
    item["description"] = meta["description"]
    return item


def _build_fallback_highlights(
    db: Session,
    run: Run,
    summary_raw: Dict[str, Any],
    catalog_subset: Dict[str, Dict[str, Any]],
) -> List[Dict[str, Any]]:
    """Synthesize ranked highlights (top-3 priority first, then all remaining earned badges) for legacy DB runs."""
    badge_ids = [str(b).strip().lower() for b in (run.badges_earned or []) if str(b).strip()]
    challenges: List[Dict[str, Any]] = []
    rare: List[Dict[str, Any]] = []
    for bid in sorted(set(badge_ids), key=_badge_rank_key):
        item = _synthesize_badge_highlight(bid, run, summary_raw, catalog_subset)
        if item is None:
            continue
        if item.get("tier") == "challenge":
            challenges.append(item)
        else:
            rare.append(item)

    chosen: List[Dict[str, Any]] = []
    if challenges:
        chosen.append(challenges[0])
    for r_item in rare:
        if len(chosen) >= 2:
            break
        if any(c["id"] == "fastest_in_west" for c in chosen) and r_item["id"] == "speedrunner":
            continue
        chosen.append(r_item)

    # Try computing Ability MVP from RunEvent rows for top-3 slot if room remains
    if len(chosen) < 3:
        ab_events = db.scalars(
            select(RunEvent).where(
                RunEvent.run_id == run.id,
                RunEvent.action_type == "use_ability",
            )
        ).all()
        ab_counter: Counter[str] = Counter()
        for ev in ab_events:
            src = _canonical_cat_name(str((ev.payload or {}).get("source_cat", "")))
            if src:
                ab_counter[src] += 1
        if ab_counter:
            top_cat, uses = ab_counter.most_common(1)[0]
            total_uses = sum(ab_counter.values())
            chosen.append(
                _enrich_highlight_item(
                    {
                        "id": "ability_mvp",
                        "kind": "stat",
                        "tier": "",
                        "title": "ABILITY MVP",
                        "name": top_cat,
                        "subtitle": "",
                        "detail": f"{uses} use" if uses == 1 else f"{uses} uses",
                        "badge_text": "",
                        "accent": "purple",
                        "cat_name": top_cat,
                        "tooltip": f"Ability MVP\nActivated {top_cat}'s ability {uses} time{'s' if uses != 1 else ''} ({total_uses} total active abilities used).",
                    },
                    catalog_subset,
                )
            )

    used_ids = {str(c["id"]).strip().lower() for c in chosen}
    for extra in challenges + rare:
        eid = str(extra["id"]).strip().lower()
        if eid not in used_ids:
            used_ids.add(eid)
            chosen.append(extra)
    return chosen


def build_public_run_summary(db: Session, run: Run) -> Dict[str, Any]:
    player = db.get(Player, run.player_id)
    raw_name = (player.display_name or "").strip() if player else ""
    is_named = bool(raw_name)
    display_name = raw_name if is_named else "Anonymous Cat"
    cat_name = (player.cat_name or "").strip() if player else ""
    wall_color = sanitize_wall_color(player.wall_color or "") if player else ""
    profile_url = f"/stats/{quote(raw_name)}" if is_named else ""

    sid = int(run.scenario_id)
    scenario_name = SCENARIO_NAMES.get(sid, f"Scenario {sid}")
    if sid == CUSTOM_SCENARIO_ID and run.scenario_code:
        scenario_display = f"Custom Scenario ({run.scenario_code})"
    else:
        scenario_display = scenario_name

    catalog_subset: Dict[str, Dict[str, Any]] = {}
    days_rows = db.scalars(
        select(RunDay).where(RunDay.run_id == run.id).order_by(RunDay.day_num.asc())
    ).all()

    days_out: List[Dict[str, Any]] = []
    cats_bought_total = 0
    tower_upgrades_total = 0
    for d in days_rows:
        bought_raw = [str(c).strip() for c in (d.cats_bought or []) if str(c).strip()]
        cats_bought_total += len(bought_raw)
        tower_upgrades_total += int(d.tower_upgrades or 0)
        # Preserve purchase order while grouping duplicates (exact match to RunStatsGraph.group_purchased_cats)
        grouped_order: List[str] = []
        grouped_counts: Dict[str, int] = {}
        for cname in bought_raw:
            canon = _canonical_cat_name(cname)
            if canon not in grouped_counts:
                grouped_order.append(canon)
                grouped_counts[canon] = 1
            else:
                grouped_counts[canon] += 1
        bought_grouped = []
        for cname in grouped_order:
            ref = _build_cat_ref(cname, catalog_subset)
            bought_grouped.append({**ref, "count": grouped_counts[cname]})

        days_out.append(
            {
                "day": int(d.day_num),
                "pop_earned": int(d.pop_earned or 0),
                "cash_earned": int(d.cash_earned or 0),
                "busted": bool(d.busted),
                "bust_reason": str(d.bust_reason or ""),
                "won": bool(d.won),
                "stars_in_house": int(d.stars_in_house or 0),
                "cats_admitted": int(d.cats_admitted or 0),
                "final_noise": int(d.final_noise or 0),
                "iou_type": str(d.iou_type or ""),
                "iou_penalty": int(d.iou_penalty or 0),
                "cats_bought": bought_grouped,
                "tower_upgrades": int(d.tower_upgrades or 0),
            }
        )

    # Group final deck
    deck_counter: Counter[str] = Counter()
    for cname in (run.final_deck or []):
        clean = _canonical_cat_name(str(cname))
        if clean:
            deck_counter[clean] += 1
    final_deck_grouped: List[Dict[str, Any]] = []
    for cname, cnt in sorted(
        deck_counter.items(),
        key=lambda kv: (not bool((_lookup_cat_meta(kv[0]) or {}).get("star", False)), -kv[1], kv[0].lower()),
    ):
        ref = _build_cat_ref(cname, catalog_subset)
        final_deck_grouped.append({**ref, "count": int(cnt)})

    summary_raw = run.summary_data if isinstance(run.summary_data, dict) else {}

    def _enrich_mvp(raw_mvp: Any) -> Optional[Dict[str, Any]]:
        if not isinstance(raw_mvp, dict):
            return None
        name = _canonical_cat_name(str(raw_mvp.get("name", "")))
        val = int(raw_mvp.get("value", 0) or 0)
        if not name or val <= 0:
            return None
        ref = _build_cat_ref(name, catalog_subset)
        return {
            "name": ref["name"],
            "value": val,
            "copies": int(raw_mvp.get("copies", deck_counter.get(ref["name"], 0)) or 0),
            "icon_url": ref["icon_url"],
        }

    pop_mvp = _enrich_mvp(summary_raw.get("pop_mvp"))
    cash_mvp = _enrich_mvp(summary_raw.get("cash_mvp"))

    raw_highlights = summary_raw.get("highlights")
    if isinstance(raw_highlights, list) and len(raw_highlights) > 0:
        highlights = [
            _enrich_highlight_item(item, catalog_subset)
            for item in raw_highlights
            if isinstance(item, dict)
        ]
    else:
        highlights = _build_fallback_highlights(db, run, summary_raw, catalog_subset)

    # Merge any earned badges not already present in highlights (e.g. runs saved before unlimited highlights)
    ranked_badge_ids = sorted(
        {str(b).strip().lower() for b in (run.badges_earned or []) if str(b).strip()},
        key=_badge_rank_key,
    )
    present_highlight_ids = {str(h.get("id", "")).strip().lower() for h in highlights}
    for bid in ranked_badge_ids:
        if bid not in present_highlight_ids:
            synth = _synthesize_badge_highlight(bid, run, summary_raw, catalog_subset)
            if synth is not None:
                present_highlight_ids.add(bid)
                highlights.append(synth)

    highlight_badge_by_id: Dict[str, Dict[str, Any]] = {}
    for h in highlights:
        if h.get("kind") == "badge":
            hid = str(h.get("id", "")).strip().lower()
            if hid and hid not in highlight_badge_by_id:
                highlight_badge_by_id[hid] = h

    badges_earned_out: List[Dict[str, Any]] = []
    for bid in ranked_badge_ids:
        meta = BADGE_BY_ID.get(bid)
        if not meta:
            continue
        rich = highlight_badge_by_id.get(bid)
        if rich is not None:
            badges_earned_out.append({**rich, "description": meta["description"]})
        else:
            synth = _synthesize_badge_highlight(bid, run, summary_raw, catalog_subset)
            if synth is not None:
                badges_earned_out.append(synth)

    days_played = int(run.days_played or len(days_out) or 0)
    days_left = int(run.days_left) if run.days_left is not None else max(0, MAX_DAYS - days_played)
    completed_at = _ensure_aware(run.completed_at) or _ensure_aware(run.last_activity_at) or _ensure_aware(run.started_at)
    share_key = run.share_id or str(run.id)

    streak_current = int(summary_raw.get("streak_current", 0) or 0)
    streak_best = int(summary_raw.get("streak_best", 0) or 0)
    streak_label = str(summary_raw.get("streak_label", "Random Streak:" if run.is_random else "Win Streak:"))

    return {
        "run_id": str(run.id),
        "share_id": run.share_id or "",
        "share_key": share_key,
        "share_path": f"/runs/{share_key}",
        "status": run.status,
        "player": {
            "display_name": display_name,
            "is_named": is_named,
            "cat_name": cat_name,
            "wall_color": wall_color,
            "profile_url": profile_url,
        },
        "scenario": {
            "id": sid,
            "name": scenario_name,
            "display_name": scenario_display,
            "difficulty": SCENARIO_DIFFICULTY.get(sid, ""),
            "code": run.scenario_code or "",
            "is_custom": sid == CUSTOM_SCENARIO_ID,
            "is_random": bool(run.is_random),
        },
        "stats": {
            "days_played": days_played,
            "max_days": MAX_DAYS,
            "days_left": days_left,
            "days_failed": int(run.days_failed or 0),
            "tower_size": int(run.final_tower_size or 5),
            "deck_size": len(run.final_deck or []),
            "total_popularity": int(run.total_popularity or 0),
            "total_cash": int(run.total_cash or 0),
            "best_pop_day": int(run.best_pop_day or 0),
            "best_cash_day": int(run.best_cash_day or 0),
            "time_seconds": int(run.time_seconds or 0),
            "time_formatted": _format_duration(int(run.time_seconds or 0)),
            "cats_bought_total": cats_bought_total,
            "tower_upgrades_total": tower_upgrades_total,
            "winning_stars": int(summary_raw.get("winning_stars", 0) or 0),
            "completed_at": completed_at.isoformat() if completed_at else None,
        },
        "mastery": {
            "first_mastered": bool(summary_raw.get("first_mastered", False)),
            "first_gold_starred": bool(summary_raw.get("first_gold_starred", False)),
            "is_mastered_clear": run.status == "won" and 0 < days_played <= STAR_MASTERY_MAX_DAYS,
            "star_mastery_max_days": STAR_MASTERY_MAX_DAYS,
        },
        "streak": {
            "label": streak_label,
            "current": streak_current,
            "best": streak_best,
        } if streak_current > 0 else None,
        "days": days_out,
        "mvps": {
            "pop": pop_mvp,
            "cash": cash_mvp,
        },
        "highlights": highlights,
        "badges_earned": badges_earned_out,
        "final_deck": final_deck_grouped,
        "cat_catalog": catalog_subset,
        "tower_icon_url": "/v1/assets/icons/tower_upgrade.png",
    }


@router.get("/v1/assets/icons/{filename}")
def get_cat_icon_asset(filename: str) -> FileResponse:
    clean = filename.strip().lower()
    if not ICON_FILENAME_RE.fullmatch(clean):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Icon not found.")
    target = (ICONS_DIR / clean).resolve()
    if not target.is_file() or target.parent != ICONS_DIR.resolve():
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Icon not found.")
    return FileResponse(
        path=target,
        media_type="image/png",
        headers={"Cache-Control": "public, max-age=86400"},
    )


@router.get(
    "/v1/runs/{run_key}/summary",
    dependencies=[Depends(rate_limit("public_run_summary", max_requests=180, window_seconds=60))],
)
def get_public_run_summary_api(run_key: str, db: Session = Depends(get_db)) -> Dict[str, Any]:
    run = resolve_public_run(db, run_key)
    if run is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Run not found.")
    return build_public_run_summary(db, run)


@router.get("/runs/{run_key}", response_class=HTMLResponse)
def public_run_summary_page(run_key: str, request: Request, db: Session = Depends(get_db)) -> HTMLResponse:
    run = resolve_public_run(db, run_key)
    template = (TEMPLATES_DIR / "run_summary.html").read_text(encoding="utf-8")

    if run is None:
        og_title = "Run Not Found · CatGame"
        og_desc = "This CatGame run summary could not be found."
        page_title = og_title
        initial_json = "null"
        status_code = status.HTTP_404_NOT_FOUND
    else:
        payload = build_public_run_summary(db, run)
        p_name = payload["player"]["display_name"]
        sc_name = payload["scenario"]["display_name"]
        st_data = payload["stats"]
        if payload["status"] == "won":
            verb = "beat"
            page_title = f"{p_name} {verb} {sc_name} in {st_data['days_played']} days! · CatGame"
            og_title = page_title
            og_desc = (
                f"VICTORY in {st_data['days_played']} days ({st_data['days_left']} left) · "
                f"Tower {st_data['tower_size']} · {st_data['deck_size']} Cats · "
                f"{st_data['total_popularity']} Pop · ${st_data['total_cash']} Cash · "
                f"{st_data['days_failed']} Busts · {st_data['time_formatted']}"
            )
        elif payload["status"] == "lost":
            page_title = f"{p_name} · {sc_name} Run Summary · CatGame"
            og_title = page_title
            og_desc = (
                f"Game Over on Day {st_data['days_played']} · "
                f"Tower {st_data['tower_size']} · {st_data['total_popularity']} Pop · "
                f"${st_data['total_cash']} Cash"
            )
        else:
            page_title = f"{p_name} · {sc_name} · CatGame"
            og_title = page_title
            og_desc = f"CatGame run summary for {sc_name} (Day {st_data['days_played']})."
        initial_json = json.dumps(payload, ensure_ascii=False).replace("</", "<\\/")
        status_code = status.HTTP_200_OK

    canonical_url = str(request.url)
    rendered = (
        template.replace("__PAGE_TITLE__", html_lib.escape(page_title))
        .replace("__OG_TITLE__", html_lib.escape(og_title))
        .replace("__OG_DESCRIPTION__", html_lib.escape(og_desc))
        .replace("__OG_URL__", html_lib.escape(canonical_url))
        .replace("__INITIAL_RUN_JSON__", initial_json)
        .replace("__RUN_KEY_JSON__", json.dumps(run_key.strip()).replace("</", "<\\/"))
    )
    return HTMLResponse(
        content=rendered,
        status_code=status_code,
        headers={"Cache-Control": "no-cache"},
    )
