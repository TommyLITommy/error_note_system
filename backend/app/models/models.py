from sqlalchemy import Column, Integer, String, Text, Boolean, DateTime, ForeignKey, Float, func
from sqlalchemy.orm import relationship
from app.database import Base
from datetime import datetime


class User(Base):
    """系统用户（管理员 / 访客）"""
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    username = Column(String(50), nullable=False, unique=True, comment="用户名")
    role = Column(String(20), nullable=False, default="guest", comment="角色：admin / guest")
    api_token = Column(String(255), nullable=False, unique=True, comment="API 访问 Token（含 Bearer 前缀）")
    created_at = Column(DateTime, default=func.now(), comment="创建时间")


class Subject(Base):
    """科目表"""
    __tablename__ = "subjects"

    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    name = Column(String(50), nullable=False, comment="学科名称")
    icon = Column(String(100), nullable=True, comment="图标标识")
    sort_order = Column(Integer, default=0, comment="排序字段")
    created_at = Column(DateTime, default=func.now(), comment="创建时间")

    # 关系
    question_types = relationship("QuestionType", back_populates="subject", cascade="all, delete-orphan")
    questions = relationship("Question", back_populates="subject")


class QuestionType(Base):
    """题型表

    user_id IS NULL：种子基础题型（全员可见、只读）
    user_id = 某用户：该用户的自定义题型（仅本人可见/可改删）
    """
    __tablename__ = "question_types"

    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    subject_id = Column(Integer, ForeignKey("subjects.id", ondelete="CASCADE"), nullable=False, comment="所属科目ID")
    user_id = Column(
        Integer,
        ForeignKey("users.id", ondelete="CASCADE"),
        nullable=True,
        index=True,
        comment="所属用户ID；空表示系统基础题型",
    )
    name = Column(String(50), nullable=False, comment="题型名称")
    description = Column(Text, nullable=True, comment="题型描述")
    sort_order = Column(Integer, default=0, comment="排序字段")
    created_at = Column(DateTime, default=func.now(), comment="创建时间")

    # 关系
    subject = relationship("Subject", back_populates="question_types")
    questions = relationship("Question", back_populates="question_type")


class Question(Base):
    """题目主表"""
    __tablename__ = "questions"

    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    subject_id = Column(Integer, ForeignKey("subjects.id", ondelete="SET NULL"), nullable=True, comment="所属科目ID")
    question_type_id = Column(Integer, ForeignKey("question_types.id", ondelete="SET NULL"), nullable=True, comment="所属题型ID")
    title = Column(Text, nullable=False, comment="题干")
    answer = Column(Text, nullable=True, comment="答案")
    analysis = Column(Text, nullable=True, comment="解析")
    difficulty = Column(Integer, default=1, comment="难度等级 1-5")
    is_public = Column(Boolean, default=False, comment="是否公开到公共库")
    contributor_id = Column(Integer, default=1, comment="贡献人ID")
    created_at = Column(DateTime, default=func.now(), comment="创建时间")
    updated_at = Column(DateTime, default=func.now(), onupdate=func.now(), comment="更新时间")

    # 关系
    subject = relationship("Subject", back_populates="questions")
    question_type = relationship("QuestionType", back_populates="questions")
    public_wrong = relationship("PublicWrongBank", back_populates="question", uselist=False, cascade="all, delete-orphan")
    user_private_wrongs = relationship("UserPrivateWrong", back_populates="question", cascade="all, delete-orphan")


class PublicWrongBank(Base):
    """公共错题库表"""
    __tablename__ = "public_wrong_bank"

    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    question_id = Column(Integer, ForeignKey("questions.id", ondelete="CASCADE"), nullable=False, unique=True, comment="关联题目ID")
    total_wrong_count = Column(Integer, default=0, comment="全网做错次数")
    total_collect_count = Column(Integer, default=0, comment="被个人收藏划归次数")
    created_at = Column(DateTime, default=func.now(), comment="创建时间")
    updated_at = Column(DateTime, default=func.now(), onupdate=func.now(), comment="更新时间")

    # 关系
    question = relationship("Question", back_populates="public_wrong")


class UserPrivateWrong(Base):
    """用户个人私有错题库表"""
    __tablename__ = "user_private_wrong"

    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    user_id = Column(Integer, nullable=False, index=True, comment="用户ID")
    question_id = Column(Integer, ForeignKey("questions.id", ondelete="CASCADE"), nullable=False, comment="关联题目ID")
    wrong_count = Column(Integer, default=1, comment="做错次数")
    source = Column(String(50), default="刷题", comment="错题来源：刷题/公共库划归/手动添加")
    personal_note = Column(Text, nullable=True, comment="个人错题笔记")
    created_at = Column(DateTime, default=func.now(), comment="创建时间")
    updated_at = Column(DateTime, default=func.now(), onupdate=func.now(), comment="更新时间")

    # 关系
    question = relationship("Question", back_populates="user_private_wrongs")


class StudyProgress(Base):
    """学习进度表"""
    __tablename__ = "study_progress"

    id = Column(Integer, primary_key=True, index=True, autoincrement=True)
    user_id = Column(Integer, nullable=False, index=True, comment="用户ID")
    question_type_id = Column(Integer, ForeignKey("question_types.id", ondelete="CASCADE"), nullable=False, comment="题型ID")
    total_count = Column(Integer, default=0, comment="做题总数")
    correct_count = Column(Integer, default=0, comment="正确题目数量")
    created_at = Column(DateTime, default=func.now(), comment="创建时间")
    updated_at = Column(DateTime, default=func.now(), onupdate=func.now(), comment="更新时间")
