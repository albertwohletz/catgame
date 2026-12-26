from __future__ import annotations

import argparse
import gzip
import json
import os
import subprocess
import tempfile
import time
from datetime import datetime, timezone
from pathlib import Path

import psycopg
import pyarrow as pa
import pyarrow.parquet as pq
from google.cloud import storage


TABLES_SQL = {
    "players": """
        SELECT id::text AS id, display_name, cat_name, created_at, updated_at
        FROM players
    """,
    "runs": """
        SELECT
            id::text AS id,
            player_id::text AS player_id,
            scenario_id,
            scenario_code,
            leaderboard_key,
            shop_cats::text AS shop_cats_json,
            status,
            days_played,
            days_left,
            days_failed,
            final_tower_size,
            final_deck::text AS final_deck_json,
            total_popularity,
            total_cash,
            best_pop_day,
            best_cash_day,
            time_seconds,
            platform,
            hidden,
            started_at,
            completed_at,
            last_activity_at
        FROM runs
    """,
    "run_days": """
        SELECT
            run_id::text AS run_id,
            day_num,
            starting_pop,
            starting_cash,
            starting_tower_size,
            starting_deck_size,
            pop_earned,
            cash_earned,
            busted,
            bust_reason,
            won,
            stars_in_house,
            cats_admitted,
            final_noise,
            iou_type,
            iou_penalty,
            cats_bought::text AS cats_bought_json,
            tower_upgrades,
            duration_ms
        FROM run_days
    """,
    "run_events": """
        SELECT
            run_id::text AS run_id,
            seq,
            day_num,
            phase,
            action_type,
            elapsed_ms,
            payload::text AS payload_json
        FROM run_events
    """,
}


def _pg_dsn() -> str:
    return (
        f"host={os.environ.get('PGHOST', 'postgres')} "
        f"port={os.environ.get('PGPORT', '5432')} "
        f"dbname={os.environ.get('PGDATABASE', 'catgame')} "
        f"user={os.environ.get('PGUSER', 'catgame')} "
        f"password={os.environ.get('PGPASSWORD', '')}"
    )


def _dump_postgres_gz(dest_path: Path) -> None:
    cmd = [
        "pg_dump",
        "--no-owner",
        "--no-privileges",
        "-h",
        os.environ.get("PGHOST", "postgres"),
        "-p",
        os.environ.get("PGPORT", "5432"),
        "-U",
        os.environ.get("PGUSER", "catgame"),
        os.environ.get("PGDATABASE", "catgame"),
    ]
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    assert proc.stdout is not None and proc.stderr is not None
    with gzip.open(dest_path, "wb") as gz_out:
        for chunk in iter(lambda: proc.stdout.read(65536), b""):
            gz_out.write(chunk)
    stderr_text = proc.stderr.read().decode("utf-8", errors="replace")
    rc = proc.wait()
    if rc != 0:
        raise RuntimeError(f"pg_dump failed (exit {rc}): {stderr_text}")


def _export_parquet_tables(out_dir: Path) -> list[Path]:
    exported: list[Path] = []
    with psycopg.connect(_pg_dsn()) as conn:
        for table_name, sql in TABLES_SQL.items():
            with conn.cursor() as cur:
                cur.execute(sql)
                col_names = [desc[0] for desc in cur.description or []]
                rows = cur.fetchall()

            columns: dict[str, list] = {name: [] for name in col_names}
            for row in rows:
                for idx, name in enumerate(col_names):
                    val = row[idx]
                    if isinstance(val, (dict, list)):
                        val = json.dumps(val)
                    columns[name].append(val)

            if rows:
                pa_table = pa.table(columns)
            else:
                pa_table = pa.table({name: pa.array([], type=pa.string()) for name in col_names})

            pq_path = out_dir / f"{table_name}.parquet"
            pq.write_table(pa_table, pq_path, compression="snappy")
            exported.append(pq_path)
    return exported


def run_once() -> None:
    bucket_name = os.environ.get("GCS_BUCKET", "").strip()
    prefix = os.environ.get("GCS_PREFIX", "catgame").strip("/")
    if not bucket_name:
        print("[backup] GCS_BUCKET is not set; skipping backup upload.", flush=True)
        return

    now = datetime.now(timezone.utc)
    ts = now.strftime("%Y%m%d_%H%M%S")
    date_part = now.strftime("%Y-%m-%d")

    client = storage.Client()
    bucket = client.bucket(bucket_name)

    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        dump_file = tmp_path / f"catgame_{ts}.sql.gz"
        print(f"[backup] Creating PostgreSQL dump {dump_file.name}...", flush=True)
        _dump_postgres_gz(dump_file)

        dump_blob = f"{prefix}/pg_dumps/{dump_file.name}"
        bucket.blob(dump_blob).upload_from_filename(str(dump_file))
        print(f"[backup] Uploaded gs://{bucket_name}/{dump_blob}", flush=True)

        pq_dir = tmp_path / "parquet"
        pq_dir.mkdir(parents=True, exist_ok=True)
        pq_files = _export_parquet_tables(pq_dir)
        for pq_file in pq_files:
            dated_blob = f"{prefix}/parquet/{date_part}/{pq_file.name}"
            latest_blob = f"{prefix}/parquet/latest/{pq_file.name}"
            bucket.blob(dated_blob).upload_from_filename(str(pq_file))
            bucket.blob(latest_blob).upload_from_filename(str(pq_file))
            print(f"[backup] Uploaded gs://{bucket_name}/{dated_blob}", flush=True)


def main() -> None:
    parser = argparse.ArgumentParser(description="CatGame PostgreSQL -> GCS backup & Parquet exporter")
    parser.add_argument("--once", action="store_true", help="Run a single backup cycle and exit")
    args = parser.parse_args()

    if args.once:
        run_once()
        return

    interval_hours = float(os.environ.get("BACKUP_INTERVAL_HOURS", "24"))
    sleep_seconds = max(300.0, interval_hours * 3600.0)
    while True:
        try:
            run_once()
        except Exception as exc:
            print(f"[backup] ERROR during backup cycle: {exc}", flush=True)
        print(f"[backup] Sleeping {sleep_seconds / 3600.0:.2f} hours until next backup...", flush=True)
        time.sleep(sleep_seconds)


if __name__ == "__main__":
    main()
