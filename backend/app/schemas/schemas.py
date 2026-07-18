from pydantic import BaseModel, Field
from typing import Optional, List
from datetime import datetime


# ========== 用户相关 ==========
class UserOut(BaseModel):
    id: int
    username: str
    role: str

    class Config:
        from_attributes = True


# ========== 基础响应 ==========
class ResponseModel(BaseModel):
    code: int = 200
    message: str = "success"
    data: Optional[dict] = None


# ========== 科目相关 ==========
class SubjectBase(BaseModel):
    name: str = Field(..., max_length=50)
    icon: Optional[str] = None
    sort_order: int = 0


class SubjectCreate(SubjectBase):
    pass


class SubjectOut(SubjectBase):
    id: int
    created_at: Optional[datetime] = None

    class Config:
        from_attributes = True


class SubjectWithCount(SubjectOut):
    question_count: int = 0


# ========== 题型相关 ==========
class QuestionTypeBase(BaseModel):
    subject_id: int
    name: str = Field(..., max_length=50)
    description: Optional[str] = None
    sort_order: int = 0


class QuestionTypeCreate(QuestionTypeBase):
    """兼容旧结构；新接口请用 QuestionTypeCreateBody"""
    pass


class QuestionTypeCreateBody(BaseModel):
    """新增自定义题型（subject_id 取自路径）"""
    name: str = Field(..., min_length=1, max_length=50)
    description: Optional[str] = None


class QuestionTypeUpdateBody(BaseModel):
    """重命名/改描述自定义题型"""
    name: Optional[str] = Field(default=None, min_length=1, max_length=50)
    description: Optional[str] = None


class QuestionTypeOut(QuestionTypeBase):
    id: int
    user_id: Optional[int] = None
    created_at: Optional[datetime] = None
    is_custom: bool = False

    class Config:
        from_attributes = True

    @classmethod
    def from_orm_type(cls, qt) -> "QuestionTypeOut":
        return cls(
            id=qt.id,
            subject_id=qt.subject_id,
            name=qt.name,
            description=qt.description,
            sort_order=qt.sort_order or 0,
            user_id=getattr(qt, "user_id", None),
            created_at=qt.created_at,
            is_custom=getattr(qt, "user_id", None) is not None,
        )


class QuestionTypeWithCount(QuestionTypeOut):
    question_count: int = 0


# ========== 题目相关 ==========
class QuestionBase(BaseModel):
    subject_id: int
    question_type_id: int
    title: str
    answer: Optional[str] = None
    analysis: Optional[str] = None
    difficulty: int = Field(default=1, ge=1, le=5)
    is_public: bool = False


class QuestionCreate(QuestionBase):
    pass


class QuestionOut(QuestionBase):
    id: int
    contributor_id: int
    created_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None

    class Config:
        from_attributes = True


class QuestionDetail(QuestionOut):
    subject_name: Optional[str] = None
    question_type_name: Optional[str] = None


# ========== 公共错题库相关 ==========
class PublicWrongBankBase(BaseModel):
    question_id: int


class PublicWrongBankCreate(PublicWrongBankBase):
    pass


class PublicWrongBankOut(BaseModel):
    id: int
    question_id: int
    total_wrong_count: int
    total_collect_count: int
    created_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None

    class Config:
        from_attributes = True


class PublicWrongBankDetail(BaseModel):
    id: int
    question_id: int
    total_wrong_count: int
    total_collect_count: int
    title: str
    answer: Optional[str] = None
    analysis: Optional[str] = None
    difficulty: int
    subject_name: Optional[str] = None
    question_type_name: Optional[str] = None
    created_at: Optional[datetime] = None


# ========== 个人私有错题相关 ==========
class UserPrivateWrongBase(BaseModel):
    question_id: int
    wrong_count: int = 1
    source: str = "刷题"
    personal_note: Optional[str] = None


class UserPrivateWrongCreate(UserPrivateWrongBase):
    pass


class UserPrivateWrongOut(BaseModel):
    id: int
    user_id: int
    question_id: int
    wrong_count: int
    source: str
    personal_note: Optional[str] = None
    created_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None

    class Config:
        from_attributes = True


class UserPrivateWrongDetail(BaseModel):
    id: int
    user_id: int
    question_id: int
    wrong_count: int
    source: str
    personal_note: Optional[str] = None
    title: str
    answer: Optional[str] = None
    analysis: Optional[str] = None
    difficulty: int
    subject_name: Optional[str] = None
    question_type_name: Optional[str] = None
    created_at: Optional[datetime] = None


# ========== 学习进度相关 ==========
class StudyProgressBase(BaseModel):
    question_type_id: int
    total_count: int = 0
    correct_count: int = 0


class StudyProgressOut(StudyProgressBase):
    id: int
    user_id: int
    created_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None

    class Config:
        from_attributes = True


# ========== 流转操作 ==========
class ContributeToPublicRequest(BaseModel):
    question_id: int


class CollectToPrivateRequest(BaseModel):
    question_id: int
    personal_note: Optional[str] = None


class AddWrongQuestionRequest(BaseModel):
    subject_id: int
    question_type_id: int
    title: str
    answer: Optional[str] = None
    analysis: Optional[str] = None
    difficulty: int = 1
    personal_note: Optional[str] = None


class WrongQuestionBatchItem(BaseModel):
    title: str
    answer: Optional[str] = None
    analysis: Optional[str] = None
    personal_note: Optional[str] = None


class BatchAddWrongQuestionRequest(BaseModel):
    subject_id: int
    question_type_id: int
    difficulty: int = Field(default=3, ge=1, le=5)
    items: List[WrongQuestionBatchItem] = Field(..., min_length=1, max_length=50)


class ExportPdfRequest(BaseModel):
    subject_id: int
    source: str = Field(default="private", description="private | public | mixed")
    question_type_id: Optional[int] = Field(
        default=None, description="为空表示混合题型"
    )
    count: int = Field(default=10, ge=1, le=50)
    shuffle: bool = False
