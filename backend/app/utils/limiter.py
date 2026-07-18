"""
自定义限流器 - 基于内存IP限流
"""
from fastapi import Request, HTTPException
from collections import defaultdict
import time
from typing import Dict, List

from app.config.settings import get_settings


class SimpleLimiter:
    """基于内存的简单IP限流器"""

    def __init__(self):
        self.requests: Dict[str, List[float]] = defaultdict(list)
        self._cleanup_threshold = 10000

    def _cleanup(self):
        now = time.time()
        for ip in list(self.requests.keys()):
            self.requests[ip] = [
                ts for ts in self.requests[ip] 
                if now - ts < 60
            ]
            if not self.requests[ip]:
                del self.requests[ip]

    def is_allowed(self, ip: str, max_requests: int = 40) -> bool:
        now = time.time()
        self.requests[ip] = [
            ts for ts in self.requests[ip] 
            if now - ts < 60
        ]

        if len(self.requests[ip]) >= max_requests:
            return False

        self.requests[ip].append(now)

        if sum(len(v) for v in self.requests.values()) > self._cleanup_threshold:
            self._cleanup()

        return True


limiter = SimpleLimiter()


def get_client_ip(request: Request) -> str:
    forwarded = request.headers.get("X-Forwarded-For")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client else "unknown"


def _rate_limit_enabled() -> bool:
    return get_settings().RATE_LIMIT_ENABLED


# ========== 可直接作为 Depends 使用的限流函数 ==========

async def check_rate_limit_40(request: Request):
    """40次/分钟限流 - 用于查询接口"""
    if not _rate_limit_enabled():
        return
    ip = get_client_ip(request)
    if not limiter.is_allowed(ip, 40):
        raise HTTPException(
            status_code=429,
            detail="请求过于频繁，请稍后再试 (限制: 40次/分钟)"
        )


async def check_rate_limit_15(request: Request):
    """15次/分钟限流 - 用于写操作接口"""
    if not _rate_limit_enabled():
        return
    ip = get_client_ip(request)
    if not limiter.is_allowed(ip, 15):
        raise HTTPException(
            status_code=429,
            detail="请求过于频繁，请稍后再试 (限制: 15次/分钟)"
        )


async def check_rate_limit_30(request: Request):
    """30次/分钟限流 - 用于导出接口"""
    if not _rate_limit_enabled():
        return
    ip = get_client_ip(request)
    if not limiter.is_allowed(ip, 30):
        raise HTTPException(
            status_code=429,
            detail="请求过于频繁，请稍后再试 (限制: 30次/分钟)"
        )
