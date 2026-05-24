from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.config import get_settings
from app.database import init_db
from app.routers import questions_router, auth_router
from app.database import AsyncSessionLocal
from app.database.seed_users import seed_users

settings = get_settings()

app = FastAPI(
    title="错题刷题管理系统",
    description="支持多科目、多题型的错题管理，包含个人私有错题库与公共共享错题库",
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc",
)

# CORS配置 - 解析逗号分隔的字符串
origins = [o.strip() for o in settings.ALLOW_ORIGINS.split(",")]

app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# 注册路由
app.include_router(questions_router)
app.include_router(auth_router)


@app.on_event("startup")
async def startup_event():
    """应用启动时初始化数据库"""
    await init_db()
    async with AsyncSessionLocal() as db:
        await seed_users(db)
    print("✅ 数据库初始化完成")


@app.get("/", tags=["健康检查"])
async def root():
    return {"message": "错题刷题管理系统 API 运行中", "version": "1.0.0"}


if __name__ == "__main__":
    import uvicorn
    uvicorn.run("app.main:app", host="0.0.0.0", port=8000, reload=True)
