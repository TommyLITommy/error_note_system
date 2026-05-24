import random
from typing import List, Literal, Optional

from sqlalchemy.ext.asyncio import AsyncSession

from app.models import User
from app.services.question_service import question_service
from app.utils.pdf_export import ExportQuestionItem, build_wrong_questions_pdf

ExportSource = Literal["private", "public", "mixed"]


class ExportService:
    @staticmethod
    async def collect_questions(
        db: AsyncSession,
        user: User,
        subject_id: int,
        source: ExportSource,
        question_type_id: Optional[int],
        count: int,
        shuffle: bool = False,
    ) -> List[ExportQuestionItem]:
        if user.role == "admin":
            source = "public"

        by_id: dict[int, ExportQuestionItem] = {}

        if source in ("private", "mixed"):
            private_list = await question_service.get_user_private_wrong_list(
                db,
                user.id,
                subject_id=subject_id,
                question_type_id=question_type_id,
                skip=0,
                limit=500,
            )
            for item in private_list:
                by_id[item.question_id] = ExportQuestionItem(
                    question_id=item.question_id,
                    title=item.title,
                    answer=item.answer,
                    analysis=item.analysis,
                    subject_name=item.subject_name,
                    question_type_name=item.question_type_name,
                    difficulty=item.difficulty,
                )

        if source in ("public", "mixed"):
            public_list = await question_service.get_public_wrong_list(
                db,
                subject_id=subject_id,
                question_type_id=question_type_id,
                skip=0,
                limit=500,
            )
            for item in public_list:
                if item.question_id not in by_id:
                    by_id[item.question_id] = ExportQuestionItem(
                        question_id=item.question_id,
                        title=item.title,
                        answer=item.answer,
                        analysis=item.analysis,
                        subject_name=item.subject_name,
                        question_type_name=item.question_type_name,
                        difficulty=item.difficulty,
                    )

        items = list(by_id.values())
        if shuffle:
            random.shuffle(items)
        return items[:count]

    @staticmethod
    async def build_pdf_export(
        db: AsyncSession,
        user: User,
        subject_id: int,
        subject_name: str,
        source: ExportSource,
        question_type_id: Optional[int],
        question_type_name: Optional[str],
        count: int,
        shuffle: bool = False,
    ) -> bytes:
        questions = await ExportService.collect_questions(
            db, user, subject_id, source, question_type_id, count, shuffle
        )

        source_labels = {
            "private": "个人错题",
            "public": "公共错题",
            "mixed": "个人+公共（混合）",
        }
        if user.role == "admin":
            source_labels["mixed"] = "公共错题"

        type_label = question_type_name if question_type_id else "混合题型"

        return build_wrong_questions_pdf(
            questions,
            username=user.username,
            subject_name=subject_name,
            type_label=type_label,
            source_label=source_labels.get(source, source),
        )


export_service = ExportService()
