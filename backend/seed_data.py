"""
初始化种子数据脚本（基础学科数据）
运行命令: python seed_data.py
如果已运行 generate_sample_images.py，则无需单独运行此脚本
"""
import asyncio
from app.database import AsyncSessionLocal, init_db
from app.models import Subject, QuestionType


async def seed():
    await init_db()
    async with AsyncSessionLocal() as db:
        from sqlalchemy import select, func
        result = await db.execute(select(func.count(Subject.id)))
        if result.scalar() > 0:
            print("⚠️ 数据库已有数据，跳过种子数据初始化")
            return

        # 数学科目
        math = Subject(name="数学", icon="📐", sort_order=1)
        db.add(math)
        await db.flush()

        math_types = [
            QuestionType(subject_id=math.id, name="选择题", description="单选/多选", sort_order=1),
            QuestionType(subject_id=math.id, name="填空题", description="数值/表达式填空", sort_order=2),
            QuestionType(subject_id=math.id, name="解答题", description="计算/证明/应用", sort_order=3),
            QuestionType(subject_id=math.id, name="函数与图像", description="函数性质、图像变换", sort_order=4),
            QuestionType(subject_id=math.id, name="几何证明", description="平面/立体几何", sort_order=5),
            QuestionType(subject_id=math.id, name="数列与不等式", description="等差/等比/不等式", sort_order=6),
        ]
        db.add_all(math_types)

        # 物理科目
        physics = Subject(name="物理", icon="⚛️", sort_order=2)
        db.add(physics)
        await db.flush()

        physics_types = [
            QuestionType(subject_id=physics.id, name="选择题", description="概念/计算选择", sort_order=1),
            QuestionType(subject_id=physics.id, name="填空题", description="单位/数值填空", sort_order=2),
            QuestionType(subject_id=physics.id, name="计算题", description="力学/电磁学计算", sort_order=3),
            QuestionType(subject_id=physics.id, name="实验题", description="实验设计与数据分析", sort_order=4),
            QuestionType(subject_id=physics.id, name="力学", description="运动学/动力学/能量", sort_order=5),
            QuestionType(subject_id=physics.id, name="电磁学", description="电场/磁场/电路", sort_order=6),
            QuestionType(subject_id=physics.id, name="热学与光学", description="热力学/波动光学", sort_order=7),
        ]
        db.add_all(physics_types)

        # 化学科目
        chemistry = Subject(name="化学", icon="🧪", sort_order=3)
        db.add(chemistry)
        await db.flush()

        chemistry_types = [
            QuestionType(subject_id=chemistry.id, name="选择题", description="概念/计算选择", sort_order=1),
            QuestionType(subject_id=chemistry.id, name="填空题", description="方程式/数值填空", sort_order=2),
            QuestionType(subject_id=chemistry.id, name="计算题", description="摩尔/浓度计算", sort_order=3),
            QuestionType(subject_id=chemistry.id, name="实验题", description="实验操作与现象", sort_order=4),
            QuestionType(subject_id=chemistry.id, name="有机化学", description="有机物性质与反应", sort_order=5),
        ]
        db.add_all(chemistry_types)

        # 生物科目
        biology = Subject(name="生物", icon="🧬", sort_order=4)
        db.add(biology)
        await db.flush()

        biology_types = [
            QuestionType(subject_id=biology.id, name="选择题", description="概念/识记选择", sort_order=1),
            QuestionType(subject_id=biology.id, name="填空题", description="名词/过程填空", sort_order=2),
            QuestionType(subject_id=biology.id, name="识图题", description="结构识别与标注", sort_order=3),
            QuestionType(subject_id=biology.id, name="实验题", description="实验设计与分析", sort_order=4),
            QuestionType(subject_id=biology.id, name="遗传计算", description="基因型/概率计算", sort_order=5),
        ]
        db.add_all(biology_types)

        await db.commit()
        print("✅ 种子数据初始化完成：数学 + 物理 + 化学 + 生物")


if __name__ == "__main__":
    asyncio.run(seed())
