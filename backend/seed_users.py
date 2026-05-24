"""单独初始化用户表：python seed_users.py"""
import asyncio
from app.database import init_db, AsyncSessionLocal
from app.database.seed_users import seed_users


async def main():
    await init_db()
    async with AsyncSessionLocal() as db:
        await seed_users(db)
    print("done")


if __name__ == "__main__":
    asyncio.run(main())
