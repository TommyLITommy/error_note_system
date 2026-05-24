"""
修复「题库有题、错题库无记录」的数据不一致。
运行: python repair_wrong_links.py
"""
import asyncio
from app.database import AsyncSessionLocal, init_db
from app.config import get_settings
from app.services import question_service


async def main():
    settings = get_settings()
    await init_db()
    async with AsyncSessionLocal() as db:
        repaired = await question_service.repair_orphan_private_wrongs(
            db, settings.DEFAULT_USER_ID
        )
        print(f"repaired {repaired} private wrong records")


if __name__ == "__main__":
    asyncio.run(main())
