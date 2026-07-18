from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, func, and_, update, delete
from sqlalchemy.orm import joinedload
from typing import List, Optional
from app.models import Subject, QuestionType, Question, PublicWrongBank, UserPrivateWrong, StudyProgress
from app.schemas import (
    QuestionCreate, QuestionOut, QuestionDetail,
    PublicWrongBankDetail, UserPrivateWrongDetail,
    ContributeToPublicRequest, CollectToPrivateRequest, AddWrongQuestionRequest,
    BatchAddWrongQuestionRequest,
    QuestionTypeCreateBody, QuestionTypeUpdateBody,
)


class QuestionService:

    # ========== 科目相关 ==========
    @staticmethod
    async def get_subjects(db: AsyncSession) -> List[Subject]:
        """获取所有科目"""
        result = await db.execute(
            select(Subject).order_by(Subject.sort_order)
        )
        return result.scalars().all()

    @staticmethod
    async def get_subject_question_types(
        db: AsyncSession,
        subject_id: int,
        user_id: Optional[int] = None,
    ) -> List[QuestionType]:
        """获取科目下可见题型：基础题型（user_id 空）+ 当前用户自定义题型"""
        from sqlalchemy import or_

        visibility = QuestionType.user_id.is_(None)
        if user_id is not None:
            visibility = or_(QuestionType.user_id.is_(None), QuestionType.user_id == user_id)

        result = await db.execute(
            select(QuestionType)
            .where(QuestionType.subject_id == subject_id, visibility)
            .order_by(QuestionType.sort_order, QuestionType.id)
        )
        return result.scalars().all()

    @staticmethod
    async def get_question_type_by_id(db: AsyncSession, type_id: int) -> Optional[QuestionType]:
        result = await db.execute(select(QuestionType).where(QuestionType.id == type_id))
        return result.scalar_one_or_none()

    @staticmethod
    async def ensure_usable_question_type(
        db: AsyncSession,
        *,
        subject_id: int,
        question_type_id: int,
        user_id: int,
    ) -> None:
        """校验题型存在、属于科目，且为系统题型或本人自定义；失败抛 ValueError"""
        qt = await QuestionService.get_question_type_by_id(db, question_type_id)
        if not qt:
            raise ValueError("题型不存在")
        if qt.subject_id != subject_id:
            raise ValueError("题型与科目不匹配")
        if qt.user_id is not None and qt.user_id != user_id:
            raise ValueError("无权使用该题型")

    @staticmethod
    async def create_question_type(
        db: AsyncSession,
        user_id: int,
        subject_id: int,
        body: QuestionTypeCreateBody,
    ) -> QuestionType:
        subject = (
            await db.execute(select(Subject).where(Subject.id == subject_id))
        ).scalar_one_or_none()
        if not subject:
            raise ValueError("科目不存在")

        name = body.name.strip()
        if not name:
            raise ValueError("题型名称不能为空")

        dup = await db.execute(
            select(QuestionType).where(
                QuestionType.subject_id == subject_id,
                QuestionType.user_id == user_id,
                QuestionType.name == name,
            )
        )
        if dup.scalar_one_or_none():
            raise ValueError("同名自定义题型已存在")

        max_order = (
            await db.execute(
                select(func.max(QuestionType.sort_order)).where(
                    QuestionType.subject_id == subject_id
                )
            )
        ).scalar()
        sort_order = (max_order or 0) + 1

        qt = QuestionType(
            subject_id=subject_id,
            user_id=user_id,
            name=name,
            description=(body.description.strip() if body.description else None) or None,
            sort_order=sort_order,
        )
        db.add(qt)
        await db.commit()
        await db.refresh(qt)
        return qt

    @staticmethod
    async def update_question_type(
        db: AsyncSession,
        user_id: int,
        type_id: int,
        body: QuestionTypeUpdateBody,
    ) -> QuestionType:
        qt = await QuestionService.get_question_type_by_id(db, type_id)
        if not qt:
            raise ValueError("题型不存在")
        if qt.user_id is None:
            raise ValueError("基础题型不可修改")
        if qt.user_id != user_id:
            raise ValueError("无权修改该题型")

        if body.name is not None:
            name = body.name.strip()
            if not name:
                raise ValueError("题型名称不能为空")
            dup = await db.execute(
                select(QuestionType).where(
                    QuestionType.subject_id == qt.subject_id,
                    QuestionType.user_id == user_id,
                    QuestionType.name == name,
                    QuestionType.id != type_id,
                )
            )
            if dup.scalar_one_or_none():
                raise ValueError("同名自定义题型已存在")
            qt.name = name

        if body.description is not None:
            qt.description = body.description.strip() or None

        await db.commit()
        await db.refresh(qt)
        return qt

    @staticmethod
    async def delete_question_type(
        db: AsyncSession,
        user_id: int,
        type_id: int,
    ) -> None:
        qt = await QuestionService.get_question_type_by_id(db, type_id)
        if not qt:
            raise ValueError("题型不存在")
        if qt.user_id is None:
            raise ValueError("基础题型不可删除")
        if qt.user_id != user_id:
            raise ValueError("无权删除该题型")

        used = (
            await db.execute(
                select(func.count(Question.id)).where(Question.question_type_id == type_id)
            )
        ).scalar() or 0
        if used > 0:
            raise ValueError(f"该题型下仍有 {used} 道题目，请先处理相关错题后再删除")

        await db.delete(qt)
        await db.commit()

    @staticmethod
    async def get_question_type_count(db: AsyncSession, question_type_id: int) -> int:
        """获取某题型下题库题目总数（仅统计 questions 表）"""
        result = await db.execute(
            select(func.count(Question.id))
            .where(Question.question_type_id == question_type_id)
        )
        return result.scalar() or 0

    @staticmethod
    async def get_question_type_wrong_count(
        db: AsyncSession,
        user_id: int,
        question_type_id: int,
        *,
        user_role: str = "guest",
    ) -> int:
        """获取某题型下当前账号可见的错题数；管理员仅统计公共库，访客为个人∪公共（去重）"""
        public_result = await db.execute(
            select(PublicWrongBank.question_id)
            .join(Question, PublicWrongBank.question_id == Question.id)
            .where(Question.question_type_id == question_type_id)
        )
        public_ids = set(public_result.scalars().all())

        if user_role == "admin":
            return len(public_ids)

        private_result = await db.execute(
            select(UserPrivateWrong.question_id)
            .join(Question, UserPrivateWrong.question_id == Question.id)
            .where(
                UserPrivateWrong.user_id == user_id,
                Question.question_type_id == question_type_id,
            )
        )
        return len(set(private_result.scalars().all()) | public_ids)

    # ========== 题目相关 ==========
    @staticmethod
    async def create_question(db: AsyncSession, question: QuestionCreate) -> Question:
        """新增题目到题库"""
        db_question = Question(
            subject_id=question.subject_id,
            question_type_id=question.question_type_id,
            title=question.title,
            answer=question.answer,
            analysis=question.analysis,
            difficulty=question.difficulty,
            is_public=question.is_public,
            contributor_id=1,
        )
        db.add(db_question)
        await db.commit()
        await db.refresh(db_question)
        return db_question

    @staticmethod
    async def get_question_by_id(db: AsyncSession, question_id: int) -> Optional[Question]:
        """根据ID获取题目"""
        result = await db.execute(
            select(Question).where(Question.id == question_id)
        )
        return result.scalar_one_or_none()

    # ========== 公共错题库相关 ==========
    @staticmethod
    def _public_wrong_base_query(
        subject_id: Optional[int] = None,
        question_type_id: Optional[int] = None,
    ):
        query = (
            select(PublicWrongBank, Question, Subject, QuestionType)
            .join(Question, PublicWrongBank.question_id == Question.id)
            .outerjoin(Subject, Question.subject_id == Subject.id)
            .outerjoin(QuestionType, Question.question_type_id == QuestionType.id)
        )
        if subject_id:
            query = query.where(Question.subject_id == subject_id)
        if question_type_id:
            query = query.where(Question.question_type_id == question_type_id)
        return query

    @staticmethod
    async def count_public_wrong(
        db: AsyncSession,
        subject_id: Optional[int] = None,
        question_type_id: Optional[int] = None,
    ) -> int:
        """统计公共错题数量"""
        query = (
            select(func.count(PublicWrongBank.id))
            .join(Question, PublicWrongBank.question_id == Question.id)
        )
        if subject_id:
            query = query.where(Question.subject_id == subject_id)
        if question_type_id:
            query = query.where(Question.question_type_id == question_type_id)
        result = await db.execute(query)
        return result.scalar() or 0

    @staticmethod
    async def get_public_wrong_list(
        db: AsyncSession,
        subject_id: Optional[int] = None,
        question_type_id: Optional[int] = None,
        skip: int = 0,
        limit: int = 100
    ) -> List[PublicWrongBankDetail]:
        """获取公共错题库列表"""
        query = QuestionService._public_wrong_base_query(subject_id, question_type_id)
        query = query.order_by(PublicWrongBank.total_wrong_count.desc())
        query = query.offset(skip).limit(limit)

        result = await db.execute(query)
        rows = result.all()

        details = []
        for pub, question, subject, qtype in rows:
            detail = PublicWrongBankDetail(
                id=pub.id,
                question_id=question.id,
                total_wrong_count=pub.total_wrong_count,
                total_collect_count=pub.total_collect_count,
                title=question.title,
                answer=question.answer,
                analysis=question.analysis,
                difficulty=question.difficulty,
                subject_name=subject.name if subject else None,
                question_type_name=qtype.name if qtype else None,
                created_at=pub.created_at,
            )
            details.append(detail)
        return details

    @staticmethod
    async def contribute_to_public(db: AsyncSession, user_id: int, question_id: int) -> bool:
        """将个人错题贡献到公共库"""
        # 检查题目是否存在
        question = await QuestionService.get_question_by_id(db, question_id)
        if not question:
            return False

        # 检查是否已在公共库
        result = await db.execute(
            select(PublicWrongBank).where(PublicWrongBank.question_id == question_id)
        )
        existing = result.scalar_one_or_none()

        if existing:
            # 更新做错次数
            existing.total_wrong_count += 1
            await db.commit()
        else:
            # 新建公共错题记录
            pub_wrong = PublicWrongBank(
                question_id=question_id,
                total_wrong_count=1,
                total_collect_count=0,
            )
            db.add(pub_wrong)

            # 更新题目为公开
            question.is_public = True
            await db.commit()

        return True

    # ========== 个人私有错题相关 ==========
    @staticmethod
    async def count_user_private_wrong(
        db: AsyncSession,
        user_id: int,
        subject_id: Optional[int] = None,
        question_type_id: Optional[int] = None,
    ) -> int:
        """统计个人私有错题数量"""
        query = (
            select(func.count(UserPrivateWrong.id))
            .join(Question, UserPrivateWrong.question_id == Question.id)
            .where(UserPrivateWrong.user_id == user_id)
        )
        if subject_id:
            query = query.where(Question.subject_id == subject_id)
        if question_type_id:
            query = query.where(Question.question_type_id == question_type_id)
        result = await db.execute(query)
        return result.scalar() or 0

    @staticmethod
    async def get_user_private_wrong_list(
        db: AsyncSession,
        user_id: int,
        subject_id: Optional[int] = None,
        question_type_id: Optional[int] = None,
        skip: int = 0,
        limit: int = 100
    ) -> List[UserPrivateWrongDetail]:
        """获取个人私有错题列表"""
        query = (
            select(UserPrivateWrong, Question, Subject, QuestionType)
            .join(Question, UserPrivateWrong.question_id == Question.id)
            .outerjoin(Subject, Question.subject_id == Subject.id)
            .outerjoin(QuestionType, Question.question_type_id == QuestionType.id)
            .where(UserPrivateWrong.user_id == user_id)
        )

        if subject_id:
            query = query.where(Question.subject_id == subject_id)
        if question_type_id:
            query = query.where(Question.question_type_id == question_type_id)

        query = query.order_by(UserPrivateWrong.created_at.desc())
        query = query.offset(skip).limit(limit)

        result = await db.execute(query)
        rows = result.all()

        details = []
        for upw, question, subject, qtype in rows:
            detail = UserPrivateWrongDetail(
                id=upw.id,
                user_id=upw.user_id,
                question_id=question.id,
                wrong_count=upw.wrong_count,
                source=upw.source,
                personal_note=upw.personal_note,
                title=question.title,
                answer=question.answer,
                analysis=question.analysis,
                difficulty=question.difficulty,
                subject_name=subject.name if subject else None,
                question_type_name=qtype.name if qtype else None,
                created_at=upw.created_at,
            )
            details.append(detail)
        return details

    @staticmethod
    async def collect_to_private(
        db: AsyncSession,
        user_id: int,
        question_id: int,
        personal_note: Optional[str] = None
    ) -> bool:
        """将公共错题划归到个人私有库"""
        # 检查题目是否存在
        question = await QuestionService.get_question_by_id(db, question_id)
        if not question:
            return False

        # 检查是否已在个人库
        result = await db.execute(
            select(UserPrivateWrong)
            .where(
                and_(
                    UserPrivateWrong.user_id == user_id,
                    UserPrivateWrong.question_id == question_id
                )
            )
        )
        existing = result.scalar_one_or_none()

        if existing:
            # 已存在则更新笔记
            if personal_note:
                existing.personal_note = personal_note
            await db.commit()
        else:
            # 新建个人错题记录
            private_wrong = UserPrivateWrong(
                user_id=user_id,
                question_id=question_id,
                wrong_count=1,
                source="公共库划归",
                personal_note=personal_note,
            )
            db.add(private_wrong)
            await db.commit()

        # 更新公共库收藏次数
        result = await db.execute(
            select(PublicWrongBank).where(PublicWrongBank.question_id == question_id)
        )
        pub = result.scalar_one_or_none()
        if pub:
            pub.total_collect_count += 1
            await db.commit()

        return True

    @staticmethod
    async def add_private_wrong(
        db: AsyncSession,
        user_id: int,
        request: AddWrongQuestionRequest
    ) -> Optional[UserPrivateWrong]:
        """手动添加个人错题"""
        await QuestionService.ensure_usable_question_type(
            db,
            subject_id=request.subject_id,
            question_type_id=request.question_type_id,
            user_id=user_id,
        )

        # 先创建题目
        db_question = Question(
            subject_id=request.subject_id,
            question_type_id=request.question_type_id,
            title=request.title,
            answer=request.answer,
            analysis=request.analysis,
            difficulty=request.difficulty,
            is_public=False,
            contributor_id=user_id,
        )
        db.add(db_question)
        await db.commit()
        await db.refresh(db_question)

        # 再创建个人错题记录
        private_wrong = UserPrivateWrong(
            user_id=user_id,
            question_id=db_question.id,
            wrong_count=1,
            source="手动添加",
            personal_note=request.personal_note,
        )
        db.add(private_wrong)
        await db.commit()
        await db.refresh(private_wrong)
        return private_wrong

    @staticmethod
    async def repair_orphan_private_wrongs(db: AsyncSession, user_id: int) -> int:
        """将题库中尚未进入个人错题库的题目补录为个人错题"""
        linked = select(UserPrivateWrong.question_id).where(
            UserPrivateWrong.user_id == user_id
        )
        result = await db.execute(
            select(Question).where(Question.id.not_in(linked))
        )
        orphans = result.scalars().all()
        if not orphans:
            return 0

        for question in orphans:
            db.add(
                UserPrivateWrong(
                    user_id=user_id,
                    question_id=question.id,
                    wrong_count=1,
                    source="题库同步",
                )
            )
        await db.commit()
        return len(orphans)

    @staticmethod
    async def batch_add_private_wrong(
        db: AsyncSession,
        user_id: int,
        request: BatchAddWrongQuestionRequest,
    ) -> int:
        """批量添加个人错题，返回成功条数"""
        success_count = 0
        for item in request.items:
            single = AddWrongQuestionRequest(
                subject_id=request.subject_id,
                question_type_id=request.question_type_id,
                title=item.title,
                answer=item.answer,
                analysis=item.analysis,
                difficulty=request.difficulty,
                personal_note=item.personal_note,
            )
            result = await QuestionService.add_private_wrong(db, user_id, single)
            if result:
                success_count += 1
        return success_count

    @staticmethod
    async def delete_private_wrong(
        db: AsyncSession,
        user_id: int,
        wrong_id: int,
    ) -> bool:
        """删除个人错题（仅本人可删，私有库为个人资产）"""
        result = await db.execute(
            select(UserPrivateWrong).where(
                UserPrivateWrong.id == wrong_id,
                UserPrivateWrong.user_id == user_id,
            )
        )
        wrong = result.scalar_one_or_none()

        if wrong:
            await db.delete(wrong)
            await db.commit()
            return True
        return False

    @staticmethod
    async def delete_public_wrong(
        db: AsyncSession,
        wrong_id: int,
        *,
        actor_role: str,
    ) -> bool:
        """从公共错题库移除（不删除题库题目及个人错题）；仅管理员"""
        if actor_role != "admin":
            return False

        result = await db.execute(
            select(PublicWrongBank).where(PublicWrongBank.id == wrong_id)
        )
        pub = result.scalar_one_or_none()
        if not pub:
            return False

        question = await QuestionService.get_question_by_id(db, pub.question_id)
        await db.delete(pub)
        if question:
            question.is_public = False
        await db.commit()
        return True

    @staticmethod
    async def auto_add_wrong_on_mistake(db: AsyncSession, user_id: int, question_id: int) -> bool:
        """刷题做错时自动存入个人错题库"""
        result = await db.execute(
            select(UserPrivateWrong)
            .where(
                and_(
                    UserPrivateWrong.user_id == user_id,
                    UserPrivateWrong.question_id == question_id
                )
            )
        )
        existing = result.scalar_one_or_none()

        if existing:
            existing.wrong_count += 1
            await db.commit()
        else:
            private_wrong = UserPrivateWrong(
                user_id=user_id,
                question_id=question_id,
                wrong_count=1,
                source="刷题",
            )
            db.add(private_wrong)
            await db.commit()

        return True

    # ========== 学习进度相关 ==========
    @staticmethod
    async def update_study_progress(
        db: AsyncSession,
        user_id: int,
        question_type_id: int,
        is_correct: bool
    ) -> bool:
        """更新学习进度"""
        result = await db.execute(
            select(StudyProgress)
            .where(
                and_(
                    StudyProgress.user_id == user_id,
                    StudyProgress.question_type_id == question_type_id
                )
            )
        )
        progress = result.scalar_one_or_none()

        if progress:
            progress.total_count += 1
            if is_correct:
                progress.correct_count += 1
            await db.commit()
        else:
            new_progress = StudyProgress(
                user_id=user_id,
                question_type_id=question_type_id,
                total_count=1,
                correct_count=1 if is_correct else 0,
            )
            db.add(new_progress)
            await db.commit()

        return True


question_service = QuestionService()
