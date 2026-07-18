from fastapi import APIRouter, Depends, Request, status
from fastapi.responses import StreamingResponse
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from typing import List, Optional
from urllib.parse import quote
from app.database import get_db
from app.dependencies import get_current_user, get_current_user_id, require_admin
from app.models import User, Subject, QuestionType
from app.schemas import (
    ResponseModel,
    SubjectOut, QuestionTypeOut, QuestionTypeWithCount,
    QuestionTypeCreateBody, QuestionTypeUpdateBody,
    QuestionCreate, QuestionOut, QuestionDetail,
    PublicWrongBankDetail, UserPrivateWrongDetail,
    ContributeToPublicRequest, CollectToPrivateRequest, AddWrongQuestionRequest,
    BatchAddWrongQuestionRequest,
    ExportPdfRequest,
)
from app.services import question_service
from app.services.export_service import export_service
from app.utils.limiter import check_rate_limit_40, check_rate_limit_15, check_rate_limit_30

router = APIRouter(prefix="/api/questions", tags=["错题管理"])


# ========== 科目相关接口 ==========
@router.get("/subjects", response_model=ResponseModel)
async def get_subjects(
    request: Request,
    db: AsyncSession = Depends(get_db),
    user_id: int = Depends(get_current_user_id),
    _rate_limit: None = Depends(check_rate_limit_40),
):
    """获取所有科目列表"""
    subjects = await question_service.get_subjects(db)
    return ResponseModel(
        data={"subjects": [SubjectOut.model_validate(s) for s in subjects]}
    )


@router.get("/subjects/{subject_id}/types", response_model=ResponseModel)
async def get_subject_question_types(
    request: Request,
    subject_id: int,
    db: AsyncSession = Depends(get_db),
    user: User = Depends(get_current_user),
    _rate_limit: None = Depends(check_rate_limit_40),
):
    """获取科目下可见题型（基础 + 本人自定义）"""
    types = await question_service.get_subject_question_types(db, subject_id, user.id)

    type_details = []
    for qt in types:
        count = await question_service.get_question_type_wrong_count(
            db, user.id, qt.id, user_role=user.role
        )
        qt_data = QuestionTypeOut.from_orm_type(qt)
        type_details.append({
            **qt_data.model_dump(),
            "question_count": count
        })

    return ResponseModel(data={"question_types": type_details})


@router.post("/subjects/{subject_id}/types", response_model=ResponseModel)
async def create_subject_question_type(
    request: Request,
    subject_id: int,
    body: QuestionTypeCreateBody,
    db: AsyncSession = Depends(get_db),
    user: User = Depends(get_current_user),
    _rate_limit: None = Depends(check_rate_limit_15),
):
    """新增当前用户的自定义题型"""
    try:
        qt = await question_service.create_question_type(db, user.id, subject_id, body)
    except ValueError as e:
        return ResponseModel(code=400, message=str(e))
    return ResponseModel(
        message="题型创建成功",
        data={"question_type": QuestionTypeOut.from_orm_type(qt).model_dump()},
    )


@router.put("/question-types/{type_id}", response_model=ResponseModel)
async def update_question_type(
    request: Request,
    type_id: int,
    body: QuestionTypeUpdateBody,
    db: AsyncSession = Depends(get_db),
    user: User = Depends(get_current_user),
    _rate_limit: None = Depends(check_rate_limit_15),
):
    """重命名/修改本人自定义题型"""
    try:
        qt = await question_service.update_question_type(db, user.id, type_id, body)
    except ValueError as e:
        msg = str(e)
        code = 403 if "无权" in msg or "基础题型" in msg else 400
        if "不存在" in msg:
            code = 404
        return ResponseModel(code=code, message=msg)
    return ResponseModel(
        message="题型已更新",
        data={"question_type": QuestionTypeOut.from_orm_type(qt).model_dump()},
    )


@router.delete("/question-types/{type_id}", response_model=ResponseModel)
async def delete_question_type(
    request: Request,
    type_id: int,
    db: AsyncSession = Depends(get_db),
    user: User = Depends(get_current_user),
    _rate_limit: None = Depends(check_rate_limit_15),
):
    """删除本人自定义题型（仍有题目引用时拒绝）"""
    try:
        await question_service.delete_question_type(db, user.id, type_id)
    except ValueError as e:
        msg = str(e)
        code = 403 if "无权" in msg or "基础题型" in msg else 400
        if "不存在" in msg:
            code = 404
        return ResponseModel(code=code, message=msg)
    return ResponseModel(message="题型已删除")


@router.get("/question-types/{question_type_id}/count", response_model=ResponseModel)
async def get_question_type_count(
    request: Request,
    question_type_id: int,
    db: AsyncSession = Depends(get_db),
    user: User = Depends(get_current_user),
    _rate_limit: None = Depends(check_rate_limit_40),
):
    """获取某题型下错题库可见题目数量"""
    count = await question_service.get_question_type_wrong_count(
        db, user.id, question_type_id, user_role=user.role
    )
    return ResponseModel(data={"question_type_id": question_type_id, "count": count})


# ========== 题目相关接口 ==========
@router.post("/", response_model=ResponseModel, status_code=status.HTTP_201_CREATED)
async def create_question(
    request: Request,
    question: QuestionCreate,
    db: AsyncSession = Depends(get_db),
    user_id: int = Depends(get_current_user_id),
    _rate_limit: None = Depends(check_rate_limit_15),
):
    """新增题库题目"""
    db_question = await question_service.create_question(db, question)
    return ResponseModel(
        data={"question": QuestionOut.model_validate(db_question)}
    )


# ========== 公共错题库接口 ==========
@router.get("/public-wrong", response_model=ResponseModel)
async def get_public_wrong_list(
    request: Request,
    subject_id: Optional[int] = None,
    question_type_id: Optional[int] = None,
    skip: int = 0,
    limit: int = 100,
    db: AsyncSession = Depends(get_db),
    user_id: int = Depends(get_current_user_id),
    _rate_limit: None = Depends(check_rate_limit_40),
):
    """获取公共错题库列表"""
    items = await question_service.get_public_wrong_list(
        db, subject_id, question_type_id, skip, limit
    )
    total = await question_service.count_public_wrong(db, subject_id, question_type_id)
    return ResponseModel(data={
        "public_wrongs": [item.model_dump() for item in items],
        "total": total,
    })


@router.post("/contribute-to-public", response_model=ResponseModel)
async def contribute_to_public(
    request: Request,
    req: ContributeToPublicRequest,
    db: AsyncSession = Depends(get_db),
    user_id: int = Depends(get_current_user_id),
    _rate_limit: None = Depends(check_rate_limit_15),
):
    """将个人错题贡献至公共库"""
    success = await question_service.contribute_to_public(db, user_id, req.question_id)
    if not success:
        return ResponseModel(code=404, message="题目不存在")
    return ResponseModel(message="已成功贡献到公共错题库")


# ========== 个人私有错题接口 ==========
@router.get("/private-wrong", response_model=ResponseModel)
async def get_private_wrong_list(
    request: Request,
    subject_id: Optional[int] = None,
    question_type_id: Optional[int] = None,
    skip: int = 0,
    limit: int = 100,
    db: AsyncSession = Depends(get_db),
    user_id: int = Depends(get_current_user_id),
    _rate_limit: None = Depends(check_rate_limit_40),
):
    """获取个人私有错题列表"""
    items = await question_service.get_user_private_wrong_list(
        db, user_id, subject_id, question_type_id, skip, limit
    )
    total = await question_service.count_user_private_wrong(
        db, user_id, subject_id, question_type_id
    )
    return ResponseModel(data={
        "private_wrongs": [item.model_dump() for item in items],
        "total": total,
    })


@router.post("/collect-to-private", response_model=ResponseModel)
async def collect_to_private(
    request: Request,
    req: CollectToPrivateRequest,
    db: AsyncSession = Depends(get_db),
    user_id: int = Depends(get_current_user_id),
    _rate_limit: None = Depends(check_rate_limit_15),
):
    """将公共错题划归到个人私有库"""
    success = await question_service.collect_to_private(
        db, user_id, req.question_id, req.personal_note
    )
    if not success:
        return ResponseModel(code=404, message="题目不存在")
    return ResponseModel(message="已成功划归到个人错题库")


@router.post("/add-private-wrong", response_model=ResponseModel)
async def add_private_wrong(
    request: Request,
    req: AddWrongQuestionRequest,
    db: AsyncSession = Depends(get_db),
    user_id: int = Depends(get_current_user_id),
    _rate_limit: None = Depends(check_rate_limit_15),
):
    """手动添加个人错题"""
    try:
        result = await question_service.add_private_wrong(db, user_id, req)
    except ValueError as e:
        return ResponseModel(code=400, message=str(e))
    if not result:
        return ResponseModel(code=500, message="添加失败")
    return ResponseModel(message="个人错题添加成功")


@router.post("/repair-orphan-wrongs", response_model=ResponseModel)
async def repair_orphan_wrongs(
    request: Request,
    db: AsyncSession = Depends(get_db),
    user_id: int = Depends(get_current_user_id),
    _rate_limit: None = Depends(check_rate_limit_15),
):
    """将题库中未关联个人错题库的题目补录进来"""
    repaired = await question_service.repair_orphan_private_wrongs(db, user_id)
    return ResponseModel(
        message=f"已补录 {repaired} 道未关联的错题",
        data={"repaired": repaired},
    )


@router.post("/batch-add-private-wrong", response_model=ResponseModel)
async def batch_add_private_wrong(
    request: Request,
    req: BatchAddWrongQuestionRequest,
    db: AsyncSession = Depends(get_db),
    user_id: int = Depends(get_current_user_id),
    _rate_limit: None = Depends(check_rate_limit_15),
):
    """批量添加个人错题（最多 50 条）"""
    try:
        success_count = await question_service.batch_add_private_wrong(db, user_id, req)
    except ValueError as e:
        return ResponseModel(code=400, message=str(e))
    total = len(req.items)
    if success_count == 0:
        return ResponseModel(code=500, message="批量导入失败")
    return ResponseModel(
        message=f"成功导入 {success_count}/{total} 条错题",
        data={"success_count": success_count, "total": total},
    )


@router.delete("/private-wrong/{wrong_id}", response_model=ResponseModel)
async def delete_private_wrong(
    request: Request,
    wrong_id: int,
    db: AsyncSession = Depends(get_db),
    user: User = Depends(get_current_user),
    _rate_limit: None = Depends(check_rate_limit_15),
):
    """删除个人错题（仅本人可删）"""
    success = await question_service.delete_private_wrong(db, user.id, wrong_id)
    if not success:
        return ResponseModel(code=403, message="错题不存在或无权删除（仅可删除本人私有错题）")
    return ResponseModel(message="个人错题已删除")


@router.delete("/public-wrong/{wrong_id}", response_model=ResponseModel)
async def delete_public_wrong(
    request: Request,
    wrong_id: int,
    db: AsyncSession = Depends(get_db),
    user: User = Depends(require_admin),
    _rate_limit: None = Depends(check_rate_limit_15),
):
    """从公共错题库移除（仅管理员）"""
    success = await question_service.delete_public_wrong(
        db, wrong_id, actor_role=user.role
    )
    if not success:
        return ResponseModel(code=404, message="公共错题不存在")
    return ResponseModel(message="已从公共错题库移除")


@router.post("/export/pdf")
async def export_wrong_questions_pdf(
    request: Request,
    req: ExportPdfRequest,
    db: AsyncSession = Depends(get_db),
    user: User = Depends(get_current_user),
    _rate_limit: None = Depends(check_rate_limit_30),
):
    """导出错题为 PDF：题目在前，答案与解析统一附在文末"""
    if req.source not in ("private", "public", "mixed"):
        return ResponseModel(code=400, message="source 须为 private、public 或 mixed")

    sub_result = await db.execute(select(Subject).where(Subject.id == req.subject_id))
    subject = sub_result.scalar_one_or_none()
    if not subject:
        return ResponseModel(code=404, message="科目不存在")

    type_name: Optional[str] = None
    if req.question_type_id:
        type_result = await db.execute(
            select(QuestionType).where(QuestionType.id == req.question_type_id)
        )
        qt = type_result.scalar_one_or_none()
        if not qt:
            return ResponseModel(code=404, message="题型不存在")
        type_name = qt.name

    pdf_bytes = await export_service.build_pdf_export(
        db,
        user,
        subject_id=req.subject_id,
        subject_name=subject.name,
        source=req.source,  # type: ignore[arg-type]
        question_type_id=req.question_type_id,
        question_type_name=type_name,
        count=req.count,
        shuffle=req.shuffle,
    )

    filename = f"{user.username}_{subject.name}_错题_{req.count}题.pdf"
    encoded = quote(filename)
    return StreamingResponse(
        iter([pdf_bytes]),
        media_type="application/pdf",
        headers={
            "Content-Disposition": f"attachment; filename*=UTF-8''{encoded}",
        },
    )
