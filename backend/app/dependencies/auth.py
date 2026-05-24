from fastapi import Depends, Header, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from app.database import get_db
from app.models import User


async def get_current_user(
    authorization: str = Header(..., alias="Authorization"),
    db: AsyncSession = Depends(get_db),
) -> User:
    """根据 Authorization 解析当前用户"""
    if not authorization:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="缺少 Authorization 请求头",
        )

    result = await db.execute(
        select(User).where(User.api_token == authorization)
    )
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Token 鉴权失败，禁止访问",
        )
    return user


async def get_current_user_id(
    user: User = Depends(get_current_user),
) -> int:
    return user.id


async def require_admin(user: User = Depends(get_current_user)) -> User:
    """仅允许 role=admin 的用户（用于删除公共错题等操作）"""
    if user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="仅管理员可执行此操作",
        )
    return user
