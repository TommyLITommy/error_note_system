from fastapi import APIRouter, Depends, Request
from sqlalchemy.ext.asyncio import AsyncSession
from app.database import get_db
from app.dependencies import get_current_user
from app.models import User
from app.schemas import ResponseModel, UserOut
from app.utils.limiter import check_rate_limit_40

router = APIRouter(prefix="/api/auth", tags=["认证"])


@router.get("/me", response_model=ResponseModel)
async def get_me(
    request: Request,
    user: User = Depends(get_current_user),
    _rate_limit: None = Depends(check_rate_limit_40),
):
    """获取当前登录用户信息"""
    return ResponseModel(
        data={"user": UserOut.model_validate(user).model_dump()}
    )
