from pydantic_settings import BaseSettings
from functools import lru_cache


class Settings(BaseSettings):
    # 数据库配置
    DATABASE_URL: str = "sqlite+aiosqlite:///./error_note.db"
    # DATABASE_URL: str = "mysql+aiomysql://user:password@localhost/error_note_db"

    # 安全密钥
    SECRET_KEY: str = "error-note-system-secret-key-2024"
    API_TOKEN: str = "Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.error-note-internal-token"

    # CORS配置
    ALLOW_ORIGINS: str = "http://localhost:3000,http://localhost:5173"

    # 限流配置（开发阶段默认关闭；生产可设 RATE_LIMIT_ENABLED=true）
    RATE_LIMIT_ENABLED: bool = False
    RATE_LIMIT_GENERAL: str = "40/minute"
    RATE_LIMIT_WRITE: str = "15/minute"
    RATE_LIMIT_EXPORT: str = "3/minute"

    # 固定测试用户
    DEFAULT_USER_ID: int = 1
    DEFAULT_USER_NAME: str = "测试用户"

    class Config:
        env_file = ".env"
        extra = "ignore"


@lru_cache()
def get_settings() -> Settings:
    return Settings()
