import os
from pathlib import Path

from dotenv import load_dotenv
from sqlalchemy import MetaData
from sqlalchemy.engine import URL
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine
from sqlalchemy.orm import DeclarativeBase

for parent in Path(__file__).resolve().parents:
    env_file = parent / ".env"
    if env_file.is_file():
        load_dotenv(env_file)
        break

naming_convention = {
    "ix": "ix_%(column_0_label)s",
    "uq": "uq_%(table_name)s_%(column_0_name)s",
    "ck": "ck_%(table_name)s_%(constraint_name)s",
    "fk": "fk_%(table_name)s_%(column_0_name)s_%(referred_table_name)s",
    "pk": "pk_%(table_name)s",
}


class Base(DeclarativeBase):
    metadata = MetaData(naming_convention=naming_convention)


def _url() -> str:
    if configured_url := os.getenv("DATABASE_URL"):
        return configured_url
    return URL.create(
        "postgresql+asyncpg",
        username=os.getenv("DATABASE_USER")
        or os.getenv("ATTENDANCE_DB_USER", "attendance_service"),
        password=os.getenv("DATABASE_PASSWORD")
        or os.getenv("ATTENDANCE_DB_PASSWORD", "attendance_service_password"),
        host=os.getenv("DATABASE_HOST", "localhost"),
        port=int(os.getenv("DATABASE_PORT") or os.getenv("POSTGRES_PORT", "5432")),
        database=os.getenv("DATABASE_NAME")
        or os.getenv("ATTENDANCE_DB_NAME", "attendance_db"),
    ).render_as_string(hide_password=False)


engine = create_async_engine(_url(), pool_pre_ping=True)
SessionLocal = async_sessionmaker(engine, expire_on_commit=False)


async def get_session():
    async with SessionLocal() as session:
        try:
            yield session
        except Exception:
            await session.rollback()
            raise
