from __future__ import annotations

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text

from app.config import get_settings
from app.db import SessionLocal
from app.routers import admin, leaderboards, players, run_summary, runs, stats


def create_app() -> FastAPI:
    settings = get_settings()
    app = FastAPI(
        title="CatGame Analytics & Leaderboard API",
        version="0.1.0",
    )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origin_list,
        allow_origin_regex=settings.cors_origin_regex or None,
        allow_credentials=False,
        allow_methods=["GET", "POST", "PATCH", "OPTIONS"],
        allow_headers=["Content-Type", "X-Player-Token", "Authorization"],
    )

    @app.get("/health", tags=["health"])
    def health() -> dict[str, str]:
        with SessionLocal() as db:
            db.execute(text("SELECT 1"))
        return {"status": "ok"}

    app.include_router(players.router)
    app.include_router(runs.router)
    app.include_router(run_summary.router)
    app.include_router(leaderboards.router)
    app.include_router(stats.router)
    app.include_router(admin.router)
    return app


app = create_app()
