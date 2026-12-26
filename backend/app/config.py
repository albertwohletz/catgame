from __future__ import annotations

from functools import lru_cache
from typing import List

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    database_url: str = "postgresql+psycopg://catgame:catgame@postgres:5432/catgame"
    admin_username: str = "admin"
    admin_password: str = "changeme-admin-password"
    cors_origins: str = "http://localhost:8000,http://127.0.0.1:8000,http://localhost:8060,http://127.0.0.1:8060"
    cors_origin_regex: str = r"^https://([a-zA-Z0-9-]+\.)?(itch\.io|itch\.zone|hwcdn\.net)$"
    rate_limit_enabled: bool = True
    max_events_per_flush: int = 500
    max_days_per_flush: int = 25
    abandoned_after_hours: int = 24
    gcs_bucket: str = ""
    gcs_prefix: str = "catgame"

    @property
    def cors_origin_list(self) -> List[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
