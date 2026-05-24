"""
错题示例图片生成 + 数据库导入脚本
运行: python generate_sample_images.py
功能:
  1. 生成数学、物理、化学、生物四个学科的示例错题图片（题目 + 答案）
  2. 自动将题目数据导入 SQLite 数据库
  3. 创建部分公共错题和个人错题数据，方便前端演示
"""
from PIL import Image, ImageDraw, ImageFont
import os
import asyncio
from sqlalchemy.ext.asyncio import create_async_engine, AsyncSession, async_sessionmaker
from sqlalchemy import select, func
from app.database import Base, init_db
from app.models import Subject, QuestionType, Question, PublicWrongBank, UserPrivateWrong

# 创建输出目录
OUTPUT_DIR = "sample_images"
os.makedirs(OUTPUT_DIR, exist_ok=True)

# 学科配置
SUBJECTS_DATA = {
    "math": {
        "name": "数学",
        "icon": "📐",
        "color": "#1E88E5",
        "bg_color": "#E3F2FD",
        "question_types": [
            {"name": "选择题", "description": "单选/多选"},
            {"name": "填空题", "description": "数值/表达式填空"},
            {"name": "解答题", "description": "计算/证明/应用"},
            {"name": "函数与图像", "description": "函数性质、图像变换"},
            {"name": "几何证明", "description": "平面/立体几何"},
        ],
        "questions": [
            {
                "type_index": 2,  # 解答题
                "title": "已知一元二次方程 x² - 5x + 6 = 0，求该方程的两个根。",
                "answer": "解：因式分解得 (x-2)(x-3)=0\n∴ x₁ = 2, x₂ = 3",
                "analysis": "利用因式分解法，将方程分解为两个一次因式的乘积。",
                "difficulty": 2,
            },
            {
                "type_index": 3,  # 函数与图像
                "title": "函数 y = x² - 4x + 3 的图像与 x 轴有几个交点？求出交点坐标。",
                "answer": "解：令 y=0，x²-4x+3=0\n(x-1)(x-3)=0\n∴ 两个交点：(1,0) 和 (3,0)",
                "analysis": "令函数值为0，解方程求与x轴交点。",
                "difficulty": 3,
            },
            {
                "type_index": 4,  # 几何证明
                "title": "在△ABC中，AB=AC，D是BC中点。求证：AD⊥BC。",
                "answer": "证明：∵ AB=AC，D是BC中点\n∴ AD是等腰三角形底边上的中线\n∴ AD也是底边上的高（三线合一）\n∴ AD⊥BC",
                "analysis": "利用等腰三角形三线合一性质。",
                "difficulty": 3,
            },
            {
                "type_index": 2,  # 解答题
                "title": "等差数列 {aₙ} 中，a₁=2，d=3，求前10项的和 S₁₀。",
                "answer": "解：Sₙ = n·a₁ + n(n-1)d/2\nS₁₀ = 10×2 + 10×9×3/2 = 20 + 135 = 155",
                "analysis": "使用等差数列求和公式直接计算。",
                "difficulty": 2,
            },
            {
                "type_index": 0,  # 选择题
                "title": "已知 sin α = 3/5，且 α 为锐角，求 cos α 的值。\nA. 3/5  B. 4/5  C. 3/4  D. 4/3",
                "answer": "B. 4/5",
                "analysis": "利用 sin²α + cos²α = 1，cos α = √(1-9/25) = 4/5。",
                "difficulty": 3,
            },
        ]
    },
    "physics": {
        "name": "物理",
        "icon": "⚛️",
        "color": "#E53935",
        "bg_color": "#FFEBEE",
        "question_types": [
            {"name": "选择题", "description": "概念/计算选择"},
            {"name": "填空题", "description": "单位/数值填空"},
            {"name": "计算题", "description": "力学/电磁学计算"},
            {"name": "实验题", "description": "实验设计与数据分析"},
            {"name": "力学", "description": "运动学/动力学/能量"},
        ],
        "questions": [
            {
                "type_index": 2,  # 计算题
                "title": "质量 m = 2kg 的物体在水平面上受到 F = 10N 的水平拉力，摩擦系数 μ = 0.3，求加速度。(g = 10m/s²)",
                "answer": "解：f = μN = μmg = 0.3×2×10 = 6N\nF合 = F - f = 10 - 6 = 4N\na = F合/m = 4/2 = 2 m/s²",
                "analysis": "先求摩擦力，再求合力，最后用牛顿第二定律。",
                "difficulty": 3,
            },
            {
                "type_index": 2,  # 计算题
                "title": "如图所示电路，R₁=4Ω，R₂=6Ω，串联接在 U=12V 电源上。求：①总电流 ②R₁两端电压",
                "answer": "解：① R总 = R₁+R₂ = 4+6 = 10Ω，I = U/R总 = 12/10 = 1.2A\n② U₁ = I·R₁ = 1.2×4 = 4.8V",
                "analysis": "串联电路总电阻等于各电阻之和。",
                "difficulty": 2,
            },
            {
                "type_index": 4,  # 力学
                "title": "小球从 h=5m 高处自由下落，求落地时的速度。(忽略空气阻力，g=10m/s²)",
                "answer": "解：mgh = ½mv²\nv = √(2gh) = √(2×10×5) = √100 = 10 m/s",
                "analysis": "利用机械能守恒定律，势能转化为动能。",
                "difficulty": 2,
            },
            {
                "type_index": 2,  # 计算题
                "title": "导体棒长 L=0.5m，在 B=0.4T 匀强磁场中以 v=2m/s 垂直切割磁感线，求感应电动势。",
                "answer": "解：E = BLv = 0.4 × 0.5 × 2 = 0.4 V",
                "analysis": "直接使用法拉第电磁感应定律公式。",
                "difficulty": 2,
            },
            {
                "type_index": 0,  # 选择题
                "title": "一束光从空气射入水中，入射角 i=45°，折射率 n=1.33，求折射角 r。(sin45°≈0.707)\nA. 30°  B. 32°  C. 45°  D. 60°",
                "answer": "B. 32°",
                "analysis": "n = sin i / sin r，sin r = 0.707/1.33 ≈ 0.532，r ≈ 32.1°。",
                "difficulty": 3,
            },
        ]
    },
    "chemistry": {
        "name": "化学",
        "icon": "🧪",
        "color": "#43A047",
        "bg_color": "#E8F5E9",
        "question_types": [
            {"name": "选择题", "description": "概念/计算选择"},
            {"name": "填空题", "description": "方程式/数值填空"},
            {"name": "计算题", "description": "摩尔/浓度计算"},
            {"name": "实验题", "description": "实验操作与现象"},
            {"name": "有机化学", "description": "有机物性质与反应"},
        ],
        "questions": [
            {
                "type_index": 1,  # 填空题
                "title": "配平下列化学方程式：____Fe + ____O₂ → ____Fe₂O₃",
                "answer": "4Fe + 3O₂ → 2Fe₂O₃",
                "analysis": "根据原子守恒配平，Fe前配4，O₂前配3。",
                "difficulty": 1,
            },
            {
                "type_index": 2,  # 计算题
                "title": "标准状况下，11.2L O₂ 的物质的量是多少？质量是多少？",
                "answer": "解：n = V/Vm = 11.2/22.4 = 0.5 mol\nm = n·M = 0.5 × 32 = 16 g",
                "analysis": "标准状况下气体摩尔体积为22.4L/mol。",
                "difficulty": 2,
            },
            {
                "type_index": 2,  # 计算题
                "title": "将 5.85g NaCl 溶于水配成 500mL 溶液，求物质的量浓度。(NaCl摩尔质量=58.5g/mol)",
                "answer": "解：n = m/M = 5.85/58.5 = 0.1 mol\nc = n/V = 0.1/0.5 = 0.2 mol/L",
                "analysis": "先求物质的量，再除以溶液体积。",
                "difficulty": 2,
            },
            {
                "type_index": 0,  # 选择题
                "title": "在反应 2KMnO₄ + 16HCl → 2KCl + 2MnCl₂ + 5Cl₂↑ + 8H₂O 中，氧化剂与还原剂的物质的量之比？\nA. 1:5  B. 1:8  C. 2:16  D. 1:4",
                "answer": "A. 1:5",
                "analysis": "氧化剂KMnO₄（Mn从+7→+2），还原剂HCl（Cl从-1→0），比例=2:10=1:5。",
                "difficulty": 4,
            },
            {
                "type_index": 0,  # 选择题
                "title": "N₂ + 3H₂ ⇌ 2NH₃ 反应中，增大压强，平衡如何移动？\nA. 正向  B. 逆向  C. 不移动  D. 无法判断",
                "answer": "A. 正向",
                "analysis": "勒夏特列原理：增大压强平衡向气体分子数减少方向（4→2）移动。",
                "difficulty": 3,
            },
        ]
    },
    "biology": {
        "name": "生物",
        "icon": "🧬",
        "color": "#FB8C00",
        "bg_color": "#FFF3E0",
        "question_types": [
            {"name": "选择题", "description": "概念/识记选择"},
            {"name": "填空题", "description": "名词/过程填空"},
            {"name": "识图题", "description": "结构识别与标注"},
            {"name": "实验题", "description": "实验设计与分析"},
            {"name": "遗传计算", "description": "基因型/概率计算"},
        ],
        "questions": [
            {
                "type_index": 0,  # 选择题
                "title": "植物细胞与动物细胞相比，特有的结构有哪些？\nA. 细胞壁、叶绿体、液泡  B. 细胞膜、细胞质、细胞核\nC. 线粒体、核糖体、内质网  D. 高尔基体、溶酶体、中心体",
                "answer": "A. 细胞壁、叶绿体、液泡",
                "analysis": "动物细胞没有细胞壁、叶绿体和中央大液泡。",
                "difficulty": 1,
            },
            {
                "type_index": 1,  # 填空题
                "title": "光合作用的总反应式是________，光反应的场所是________，暗反应的场所是________。",
                "answer": "6CO₂ + 6H₂O → C₆H₁₂O₆ + 6O₂；类囊体薄膜；叶绿体基质",
                "analysis": "光合作用分为光反应（类囊体薄膜）和暗反应（叶绿体基质）两个阶段。",
                "difficulty": 2,
            },
            {
                "type_index": 0,  # 选择题
                "title": "孟德尔第一定律（分离定律）的实质是？\nA. 等位基因分离  B. 非等位基因自由组合\nC. 基因突变  D. 染色体变异",
                "answer": "A. 等位基因分离",
                "analysis": "分离定律实质：减数分裂时，等位基因随同源染色体分开而分离。",
                "difficulty": 3,
            },
            {
                "type_index": 1,  # 填空题
                "title": "DNA复制的特点是________复制，需要的酶有________和________。",
                "answer": "半保留；解旋酶；DNA聚合酶",
                "analysis": "DNA复制是半保留复制，需要解旋酶解开双链，DNA聚合酶合成新链。",
                "difficulty": 3,
            },
            {
                "type_index": 0,  # 选择题
                "title": "生态系统的能量传递效率约为多少？\nA. 1%~5%  B. 10%~20%  C. 50%~60%  D. 80%~90%",
                "answer": "B. 10%~20%",
                "analysis": "能量在食物链中单向流动，相邻营养级间传递效率约10%~20%。",
                "difficulty": 2,
            },
        ]
    },
}


def get_font(size: int):
    """获取字体"""
    font_paths = [
        "C:/Windows/Fonts/simhei.ttf",
        "C:/Windows/Fonts/simsun.ttc",
        "C:/Windows/Fonts/msyh.ttc",
        "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc",
        "/System/Library/Fonts/PingFang.ttc",
    ]
    for path in font_paths:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def wrap_text(text: str, max_width: int, font, draw: ImageDraw.ImageDraw) -> list:
    """自动换行"""
    lines = []
    for paragraph in text.split("\n"):
        current_line = ""
        for char in paragraph:
            test_line = current_line + char
            bbox = draw.textbbox((0, 0), test_line, font=font)
            if bbox[2] - bbox[0] > max_width and current_line:
                lines.append(current_line)
                current_line = char
            else:
                current_line = test_line
        if current_line:
            lines.append(current_line)
    return lines


def generate_question_image(subject_key: str, q_index: int, q_data: dict, subject_info: dict, is_answer: bool = False):
    """生成单张错题图片"""
    width, height = 800, 1000
    img = Image.new("RGB", (width, height), subject_info["bg_color"])
    draw = ImageDraw.Draw(img)

    font_title = get_font(28)
    font_header = get_font(22)
    font_text = get_font(20)
    font_small = get_font(16)

    draw.rectangle([0, 0, width, 80], fill=subject_info["color"])

    label = "【答案】" if is_answer else "【题目】"
    header_text = f"{subject_info['name']} {label} 第{q_index+1}题"
    bbox = draw.textbbox((0, 0), header_text, font=font_header)
    text_w = bbox[2] - bbox[0]
    draw.text(((width - text_w) // 2, 25), header_text, fill="white", font=font_header)

    margin = 50
    y = 110
    content_width = width - margin * 2

    if not is_answer:
        draw.text((margin, y), q_data.get("display_title", ""), fill=subject_info["color"], font=font_title)
        y += 50

        lines = wrap_text(q_data["title"], content_width, font_text, draw)
        for line in lines:
            draw.text((margin, y), line, fill="#333333", font=font_text)
            y += 35

        y = height - 60
        draw.rectangle([0, height-50, width, height], fill="#F5F5F5")
        draw.text((margin, height-40), "💡 思考后查看答案", fill="#999999", font=font_small)
    else:
        draw.text((margin, y), q_data.get("display_title", ""), fill=subject_info["color"], font=font_title)
        y += 50

        draw.text((margin, y), "【答案】", fill="#E53935", font=font_header)
        y += 40

        lines = wrap_text(q_data["answer"], content_width, font_text, draw)
        for line in lines:
            draw.text((margin, y), line, fill="#333333", font=font_text)
            y += 35

        y += 20
        draw.text((margin, y), "【解析】", fill="#1E88E5", font=font_header)
        y += 40

        lines = wrap_text(q_data["analysis"], content_width, font_text, draw)
        for line in lines:
            draw.text((margin, y), line, fill="#666666", font=font_text)
            y += 35

        y = height - 60
        draw.rectangle([0, height-50, width, height], fill=subject_info["color"])
        draw.text((margin, height-40), f"📚 {subject_info['name']} 错题本", fill="white", font=font_small)

    suffix = "answer" if is_answer else "question"
    filename = f"{subject_key}_{q_index+1:02d}_{suffix}.png"
    filepath = os.path.join(OUTPUT_DIR, filename)
    img.save(filepath, "PNG")
    print(f"    ✓ 图片: {filename}")
    return filepath


async def seed_database():
    """将示例数据导入数据库"""
    from app.config import get_settings
    from app.database import engine, AsyncSessionLocal

    settings = get_settings()

    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    async with AsyncSessionLocal() as db:
        # 检查是否已有数据
        result = await db.execute(select(func.count(Subject.id)))
        count = result.scalar()
        if count > 0:
            print("  ⚠️ 数据库已有数据，跳过导入")
            return

        print("  📥 开始导入数据库...")

        subject_id_map = {}
        question_type_id_map = {}

        # 1. 创建科目
        for idx, (key, data) in enumerate(SUBJECTS_DATA.items()):
            subject = Subject(
                name=data["name"],
                icon=data["icon"],
                sort_order=idx + 1,
            )
            db.add(subject)
            await db.flush()
            subject_id_map[key] = subject.id
            print(f"    ✓ 科目: {data['name']} (ID={subject.id})")

            # 2. 创建题型
            type_ids = []
            for t_idx, qt_data in enumerate(data["question_types"]):
                qt = QuestionType(
                    subject_id=subject.id,
                    name=qt_data["name"],
                    description=qt_data["description"],
                    sort_order=t_idx + 1,
                )
                db.add(qt)
                await db.flush()
                type_ids.append(qt.id)
                print(f"      ✓ 题型: {qt_data['name']} (ID={qt.id})")

            question_type_id_map[key] = type_ids

            # 3. 创建题目
            question_id_map = []
            for q_idx, q_data in enumerate(data["questions"]):
                type_id = type_ids[q_data["type_index"]]
                question = Question(
                    subject_id=subject.id,
                    question_type_id=type_id,
                    title=q_data["title"].replace("\n", ""),
                    answer=q_data["answer"].replace("\n", ""),
                    analysis=q_data["analysis"].replace("\n", ""),
                    difficulty=q_data["difficulty"],
                    is_public=False,
                    contributor_id=1,
                )
                db.add(question)
                await db.flush()
                question_id_map.append(question.id)
                print(f"      ✓ 题目: {key}_{q_idx+1} (ID={question.id})")

            # 4. 将部分题目加入公共错题库（每科前3题）
            for q_idx in range(min(3, len(question_id_map))):
                pub = PublicWrongBank(
                    question_id=question_id_map[q_idx],
                    total_wrong_count=random.randint(5, 50),
                    total_collect_count=random.randint(1, 15),
                )
                db.add(pub)

                # 更新题目为公开
                result = await db.execute(select(Question).where(Question.id == question_id_map[q_idx]))
                q = result.scalar_one()
                q.is_public = True
                print(f"      ✓ 公共错题: 题目ID={question_id_map[q_idx]}")

            # 5. 将全部题目加入个人私有错题库（与侧边栏计数、列表展示一致）
            for q_idx, q_id in enumerate(question_id_map):
                private = UserPrivateWrong(
                    user_id=1,
                    question_id=q_id,
                    wrong_count=random.randint(1, 5),
                    source="刷题" if q_idx == 0 else "公共库划归",
                    personal_note=f"这道题容易出错，需要重点复习！" if q_idx == 0 else None,
                )
                db.add(private)
                print(f"      ✓ 个人错题: 题目ID={q_id}")

        await db.commit()
        print("  ✅ 数据库导入完成！")


async def main():
    print("=" * 60)
    print("错题示例图片生成 + 数据库导入工具")
    print("=" * 60)
    print(f"图片输出目录: {os.path.abspath(OUTPUT_DIR)}")
    print()

    # 先生成图片
    total_images = 0
    for subject_key, subject_data in SUBJECTS_DATA.items():
        print(f"📚 正在生成 {subject_data['name']} 学科图片...")
        for i, q in enumerate(subject_data["questions"]):
            # 提取标题
            title = q["title"].split("\n")[0] if "\n" in q["title"] else q["title"][:20]
            q["display_title"] = title

            generate_question_image(subject_key, i, q, subject_data, is_answer=False)
            generate_question_image(subject_key, i, q, subject_data, is_answer=True)
            total_images += 2
        print()

    print(f"✅ 图片生成完成！共 {total_images} 张")
    print()

    # 再导入数据库
    print("🗄️ 正在导入数据库...")
    await seed_database()

    print()
    print("=" * 60)
    print("🎉 全部完成！")
    print("=" * 60)
    print()
    print("📁 文件输出:")
    print(f"   图片目录: {os.path.abspath(OUTPUT_DIR)}")
    print(f"   数据库:  backend/error_note.db")
    print()
    print("📊 数据概览:")
    for key, data in SUBJECTS_DATA.items():
        print(f"   {data['icon']} {data['name']}: {len(data['questions'])} 题, {len(data['question_types'])} 种题型")
    print()
    print("🚀 启动后端后，前端即可看到演示数据！")
    print("   后端: python -m app.main")
    print("   前端: npm run dev")


if __name__ == "__main__":
    import random
    asyncio.run(main())
