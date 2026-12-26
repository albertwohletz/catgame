#!/usr/bin/env python3
"""Compare live CatGame player balance metrics from the backend against local sim/ reports.

Example:
  python3 backend/scripts/compare_with_sim.py \
      --api-url https://api.yourdomain.com \
      --admin-user admin \
      --admin-pass "$ADMIN_PASSWORD" \
      --sim-report /tmp/balance_report.json
"""
from __future__ import annotations

import argparse
import base64
import json
import sys
import urllib.request
from pathlib import Path
from typing import Any, Dict, Optional


def _fetch_admin_json(api_url: str, path: str, user: str, password: str) -> Dict[str, Any]:
    url = api_url.rstrip("/") + path
    token = base64.b64encode(f"{user}:{password}".encode("utf-8")).decode("ascii")
    req = urllib.request.Request(url, headers={"Authorization": f"Basic {token}"})
    with urllib.request.urlopen(req, timeout=20) as resp:
        return json.loads(resp.read().decode("utf-8"))


def _load_sim_report(path: Optional[str]) -> Dict[int, Dict[str, Any]]:
    if not path:
        return {}
    raw = json.loads(Path(path).read_text(encoding="utf-8"))
    by_scenario: Dict[int, Dict[str, Any]] = {}
    items = raw if isinstance(raw, list) else raw.get("scenarios", raw.get("results", []))
    if isinstance(items, list):
        for entry in items:
            if isinstance(entry, dict) and "scenario_id" in entry:
                by_scenario[int(entry["scenario_id"])] = entry
    return by_scenario


def main() -> int:
    parser = argparse.ArgumentParser(description="Compare real CatGame backend metrics with sim/ reports.")
    parser.add_argument("--api-url", required=True, help="Backend base URL, e.g. https://api.yourdomain.com")
    parser.add_argument("--admin-user", default="admin")
    parser.add_argument("--admin-pass", required=True)
    parser.add_argument("--scenario", type=int, default=None, help="Optional scenario_id for cat breakdown")
    parser.add_argument("--sim-report", default=None, help="Optional JSON output from sim/run_sim.sh")
    args = parser.parse_args()

    scen_data = _fetch_admin_json(args.api_url, "/admin/api/scenarios", args.admin_user, args.admin_pass)
    sim_map = _load_sim_report(args.sim_report)

    print("\n=== SCENARIO BALANCE (REAL PLAYERS vs SIM) ===")
    header = f"{'Scenario':<24} {'Runs':>5} {'Win%':>6} {'AvgDay':>7} {'Bust/R':>7} {'IOU/R':>6}"
    if sim_map:
        header += f" {'SimWin%':>8} {'SimDay':>7}"
    print(header)
    print("-" * len(header))

    for row in scen_data.get("scenarios", []):
        sid = row["scenario_id"]
        wr = f"{row['completed_win_rate']}%" if row["completed_win_rate"] is not None else "—"
        avg_d = f"{row['avg_clear_day']}" if row["avg_clear_day"] is not None else "—"
        line = f"{row['scenario_name']:<24} {row['total_runs']:>5} {wr:>6} {avg_d:>7} {row['avg_busts_per_run']:>7} {row['avg_ious_per_run']:>6}"
        if sim_map:
            s = sim_map.get(sid)
            if s:
                swr = f"{round(float(s.get('win_rate', 0)) * (100 if float(s.get('win_rate', 0)) <= 1 else 1), 1)}%"
                sday = f"{s.get('avg_clear_day', '—')}"
                line += f" {swr:>8} {sday:>7}"
            else:
                line += f" {'—':>8} {'—':>7}"
        print(line)

    q = f"?scenario_id={args.scenario}" if args.scenario is not None else ""
    cat_data = _fetch_admin_json(args.api_url, f"/admin/api/cats{q}", args.admin_user, args.admin_pass)
    print(f"\n=== CAT IMPACT (Baseline WR: {cat_data.get('baseline_win_rate')}%, Completed Runs: {cat_data.get('completed_runs')}) ===")
    print(f"{'Cat':<22} {'Runs':>5} {'Buy%':>6} {'1stDay':>6} {'Win%':>6} {'Delta':>7} {'Undos':>5}")
    print("-" * 64)
    for c in cat_data.get("cats", [])[:30]:
        wr = f"{c['win_rate_when_bought']}%" if c["win_rate_when_bought"] is not None else "—"
        delta = f"{c['win_rate_delta']:+.1f}%" if c["win_rate_delta"] is not None else "—"
        fday = f"{c['avg_first_buy_day']}" if c["avg_first_buy_day"] is not None else "—"
        print(f"{c['cat']:<22} {c['runs_bought_in']:>5} {c['buy_rate']:>5.1f}% {fday:>6} {wr:>6} {delta:>7} {c['undo_count']:>5}")

    return 0


if __name__ == "__main__":
    sys.exit(main())
