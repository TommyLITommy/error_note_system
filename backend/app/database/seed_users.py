"""初始化 1 个管理员 + 10 个访客账号"""
from sqlalchemy import select, func
from sqlalchemy.ext.asyncio import AsyncSession
from app.models import User

# 与前端 constants/users.ts 保持一致
ADMIN_TOKEN = "Bearer error-note-admin-token"
GUEST_TOKENS = [f"Bearer error-note-guest-{i:02d}" for i in range(1, 11)]


async def seed_users(db: AsyncSession) -> None:
    result = await db.execute(select(func.count(User.id)))
    if (result.scalar() or 0) > 0:
        return

    admin = User(
        id=1,
        username="admin",
        role="admin",
        api_token=ADMIN_TOKEN,
    )
    db.add(admin)

    for i, token in enumerate(GUEST_TOKENS, start=1):
        db.add(
            User(
                id=i + 1,
                username=f"guest{i}",
                role="guest",
                api_token=token,
            )
        )

    await db.commit()
    print("  users seeded: 1 admin + 10 guests")
