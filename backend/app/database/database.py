from sqlalchemy.ext.asyncio import create_async_engine, AsyncSession, async_sessionmaker
from sqlalchemy.orm import declarative_base
from app.config import get_settings

settings = get_settings()

# 异步引擎
engine = create_async_engine(
    settings.DATABASE_URL,
    echo=False,
    future=True,
)

# 异步会话工厂
AsyncSessionLocal = async_sessionmaker(
    engine,
    class_=AsyncSession,
    expire_on_commit=False,
    autoflush=False,
)

# 声明基类
Base = declarative_base()


async def get_db() -> AsyncSession:
    """依赖注入：获取数据库会话"""
    async with AsyncSessionLocal() as session:
        try:
            yield session
        finally:
            await session.close()


def _ensure_question_types_user_id(sync_conn):
    """已有库补列：question_types.user_id（create_all 不会 ALTER）"""
    from sqlalchemy import text, inspect

    insp = inspect(sync_conn)
    if "question_types" not in insp.get_table_names():
        return
    cols = {c["name"] for c in insp.get_columns("question_types")}
    if "user_id" in cols:
        return
    # SQLite / MySQL 均可接受的可空整型列
    sync_conn.execute(text("ALTER TABLE question_types ADD COLUMN user_id INTEGER"))


async def init_db():
    """初始化数据库：创建所有表，并补齐增量列"""
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
        await conn.run_sync(_ensure_question_types_user_id)
