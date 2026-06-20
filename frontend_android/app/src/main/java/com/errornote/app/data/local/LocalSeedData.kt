package com.errornote.app.data.local

import com.errornote.app.data.local.entity.*

/**
 * APP 内置离线种子数据：数学 / 物理 / 化学 + 默认错题。
 * 首次安装或本地库为空时写入；联网后可被后台数据覆盖。
 */
object LocalSeedData {

    val subjects = listOf(
        SubjectEntity(1, "数学", "📐", 1, null),
        SubjectEntity(2, "物理", "⚛️", 2, null),
        SubjectEntity(3, "化学", "🧪", 3, null),
    )

    val questionTypes = listOf(
        QuestionTypeEntity(1, 1, "选择题", "单选/多选", 1, null, 2),
        QuestionTypeEntity(2, 1, "填空题", "数值/表达式填空", 2, null, 1),
        QuestionTypeEntity(3, 1, "解答题", "计算/证明/应用", 3, null, 1),
        QuestionTypeEntity(4, 2, "选择题", "概念/计算选择", 1, null, 2),
        QuestionTypeEntity(5, 2, "计算题", "力学/电磁学计算", 2, null, 1),
        QuestionTypeEntity(6, 2, "实验题", "实验设计与数据分析", 3, null, 0),
        QuestionTypeEntity(7, 3, "选择题", "概念/计算选择", 1, null, 2),
        QuestionTypeEntity(8, 3, "填空题", "方程式/数值填空", 2, null, 1),
        QuestionTypeEntity(9, 3, "计算题", "摩尔/浓度计算", 3, null, 0),
    )

    val publicWrongs = listOf(
        PublicWrongEntity(
            id = 201, question_id = 101, total_wrong_count = 12, total_collect_count = 5,
            title = "已知函数 f(x)=x²-2x+1，求 f(3) 的值。",
            answer = "4", analysis = "代入 x=3：f(3)=9-6+1=4。",
            difficulty = 2, subject_id = 1, subject_name = "数学",
            question_type_id = 1, question_type_name = "选择题", created_at = null
        ),
        PublicWrongEntity(
            id = 202, question_id = 102, total_wrong_count = 8, total_collect_count = 3,
            title = "解方程：2x+5=13",
            answer = "x=4", analysis = "移项得 2x=8，故 x=4。",
            difficulty = 1, subject_id = 1, subject_name = "数学",
            question_type_id = 2, question_type_name = "填空题", created_at = null
        ),
        PublicWrongEntity(
            id = 203, question_id = 103, total_wrong_count = 15, total_collect_count = 7,
            title = "一物体以 10 m/s 的初速度匀加速运动，加速度 2 m/s²，求 5 s 末速度。",
            answer = "20 m/s", analysis = "v=v₀+at=10+2×5=20 m/s。",
            difficulty = 3, subject_id = 2, subject_name = "物理",
            question_type_id = 5, question_type_name = "计算题", created_at = null
        ),
        PublicWrongEntity(
            id = 204, question_id = 104, total_wrong_count = 6, total_collect_count = 2,
            title = "牛顿第一定律又称为____定律。",
            answer = "惯性", analysis = "牛顿第一定律描述物体在不受外力时保持静止或匀速直线运动。",
            difficulty = 1, subject_id = 2, subject_name = "物理",
            question_type_id = 4, question_type_name = "选择题", created_at = null
        ),
        PublicWrongEntity(
            id = 205, question_id = 105, total_wrong_count = 10, total_collect_count = 4,
            title = "写出碳酸钙与盐酸反应的化学方程式。",
            answer = "CaCO₃+2HCl=CaCl₂+H₂O+CO₂↑",
            analysis = "碳酸钙与盐酸反应生成氯化钙、水和二氧化碳。",
            difficulty = 2, subject_id = 3, subject_name = "化学",
            question_type_id = 8, question_type_name = "填空题", created_at = null
        ),
        PublicWrongEntity(
            id = 206, question_id = 106, total_wrong_count = 9, total_collect_count = 6,
            title = "标准状况下，11.2 L CO₂ 的物质的量为多少？",
            answer = "0.5 mol", analysis = "n=V/Vm=11.2/22.4=0.5 mol。",
            difficulty = 3, subject_id = 3, subject_name = "化学",
            question_type_id = 9, question_type_name = "计算题", created_at = null
        ),
    )

    /** 默认访客 guest1（user_id=2）的私有错题 */
    val privateWrongs = listOf(
        PrivateWrongEntity(
            id = 301, user_id = 2, question_id = 107, wrong_count = 2, source = "import",
            personal_note = "三角函数公式记混了",
            title = "求 sin30°+cos60° 的值。",
            answer = "1", analysis = "sin30°=0.5，cos60°=0.5，和为 1。",
            difficulty = 2, subject_id = 1, subject_name = "数学",
            question_type_id = 1, question_type_name = "选择题", created_at = null
        ),
        PrivateWrongEntity(
            id = 302, user_id = 2, question_id = 108, wrong_count = 1, source = "import",
            personal_note = null,
            title = "证明：等腰三角形两底角相等。",
            answer = "作顶角平分线，用全等三角形证明。",
            analysis = "作顶角平分线后，可证两个三角形全等，对应角相等。",
            difficulty = 4, subject_id = 1, subject_name = "数学",
            question_type_id = 3, question_type_name = "解答题", created_at = null
        ),
        PrivateWrongEntity(
            id = 303, user_id = 2, question_id = 109, wrong_count = 3, source = "import",
            personal_note = "单位换算易错",
            title = "将 72 km/h 换算为 m/s。",
            answer = "20 m/s", analysis = "72÷3.6=20 m/s。",
            difficulty = 2, subject_id = 2, subject_name = "物理",
            question_type_id = 5, question_type_name = "计算题", created_at = null
        ),
        PrivateWrongEntity(
            id = 304, user_id = 2, question_id = 110, wrong_count = 1, source = "collect",
            personal_note = "从公共库收藏",
            title = "牛顿第一定律又称为____定律。",
            answer = "惯性", analysis = "牛顿第一定律描述物体在不受外力时保持静止或匀速直线运动。",
            difficulty = 1, subject_id = 2, subject_name = "物理",
            question_type_id = 4, question_type_name = "选择题", created_at = null
        ),
        PrivateWrongEntity(
            id = 305, user_id = 2, question_id = 111, wrong_count = 2, source = "import",
            personal_note = null,
            title = "水的化学式是____。",
            answer = "H₂O", analysis = "水由两个氢原子和一个氧原子组成。",
            difficulty = 1, subject_id = 3, subject_name = "化学",
            question_type_id = 7, question_type_name = "选择题", created_at = null
        ),
        PrivateWrongEntity(
            id = 306, user_id = 2, question_id = 112, wrong_count = 1, source = "import",
            personal_note = "配平方程式",
            title = "配平：Fe+HCl=FeCl₂+H₂",
            answer = "Fe+2HCl=FeCl₂+H₂", analysis = "铁与盐酸反应生成氯化亚铁和氢气，氢原子配平为 2。",
            difficulty = 2, subject_id = 3, subject_name = "化学",
            question_type_id = 8, question_type_name = "填空题", created_at = null
        ),
    )

    suspend fun seedIfEmpty(dao: ErrorNoteDao) {
        if (dao.subjectCount() > 0) return
        dao.insertSubjects(subjects)
        dao.insertQuestionTypes(questionTypes)
        dao.insertPublicWrongs(publicWrongs)
        dao.insertPrivateWrongs(privateWrongs)
    }
}
