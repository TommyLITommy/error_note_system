import Foundation

/// 内置离线种子数据，与 Android LocalSeedData 一致
enum LocalSeedData {

    static let subjects: [(Int, String, String?, Int)] = [
        (1, "数学", "📐", 1),
        (2, "物理", "⚛️", 2),
        (3, "化学", "🧪", 3),
    ]

    static let questionTypes: [(Int, Int, String, String?, Int, Int)] = [
        (1, 1, "选择题", "单选/多选", 1, 2),
        (2, 1, "填空题", "数值/表达式填空", 2, 1),
        (3, 1, "解答题", "计算/证明/应用", 3, 1),
        (4, 2, "选择题", "概念/计算选择", 1, 2),
        (5, 2, "计算题", "力学/电磁学计算", 2, 1),
        (6, 2, "实验题", "实验设计与数据分析", 3, 0),
        (7, 3, "选择题", "概念/计算选择", 1, 2),
        (8, 3, "填空题", "方程式/数值填空", 2, 1),
        (9, 3, "计算题", "摩尔/浓度计算", 3, 0),
    ]

    static func seedIfEmpty(db: LocalDatabase) throws {
        guard try db.subjectCount() == 0 else { return }
        for s in subjects {
            try db.insertSubject(id: s.0, name: s.1, icon: s.2, sortOrder: s.3)
        }
        for t in questionTypes {
            try db.insertQuestionType(id: t.0, subjectId: t.1, name: t.2, description: t.3, sortOrder: t.4, questionCount: t.5)
        }
        try seedPublicWrongs(db: db)
        try seedPrivateWrongs(db: db)
    }

    private static func seedPublicWrongs(db: LocalDatabase) throws {
        let rows: [(Int, Int, Int, Int, String, String?, String?, Int, Int, String?, Int, String?)] = [
            (201, 101, 12, 5, "已知函数 f(x)=x²-2x+1，求 f(3) 的值。", "4", "代入 x=3：f(3)=9-6+1=4。", 2, 1, "数学", 1, "选择题"),
            (202, 102, 8, 3, "解方程：2x+5=13", "x=4", "移项得 2x=8，故 x=4。", 1, 1, "数学", 2, "填空题"),
            (203, 103, 15, 7, "一物体以 10 m/s 的初速度匀加速运动，加速度 2 m/s²，求 5 s 末速度。", "20 m/s", "v=v₀+at=10+2×5=20 m/s。", 3, 2, "物理", 5, "计算题"),
            (204, 104, 6, 2, "牛顿第一定律又称为____定律。", "惯性", "牛顿第一定律描述物体在不受外力时保持静止或匀速直线运动。", 1, 2, "物理", 4, "选择题"),
            (205, 105, 10, 4, "写出碳酸钙与盐酸反应的化学方程式。", "CaCO₃+2HCl=CaCl₂+H₂O+CO₂↑", "碳酸钙与盐酸反应生成氯化钙、水和二氧化碳。", 2, 3, "化学", 8, "填空题"),
            (206, 106, 9, 6, "标准状况下，11.2 L CO₂ 的物质的量为多少？", "0.5 mol", "n=V/Vm=11.2/22.4=0.5 mol。", 3, 3, "化学", 9, "计算题"),
        ]
        for r in rows {
            try db.insertPublicWrong(
                id: r.0, questionId: r.1, totalWrong: r.2, totalCollect: r.3,
                title: r.4, answer: r.5, analysis: r.6, difficulty: r.7,
                subjectId: r.8, subjectName: r.9, typeId: r.10, typeName: r.11, createdAt: nil
            )
        }
    }

    private static func seedPrivateWrongs(db: LocalDatabase) throws {
        let rows: [(Int, Int, Int, Int, String, String?, String, String?, String?, Int, Int, String?, Int, String?)] = [
            (301, 2, 107, 2, "import", "三角函数公式记混了", "求 sin30°+cos60° 的值。", "1", "sin30°=0.5，cos60°=0.5，和为 1。", 2, 1, "数学", 1, "选择题"),
            (302, 2, 108, 1, "import", nil, "证明：等腰三角形两底角相等。", "作顶角平分线，用全等三角形证明。", "作顶角平分线后，可证两个三角形全等，对应角相等。", 4, 1, "数学", 3, "解答题"),
            (303, 2, 109, 3, "import", "单位换算易错", "将 72 km/h 换算为 m/s。", "20 m/s", "72÷3.6=20 m/s。", 2, 2, "物理", 5, "计算题"),
            (304, 2, 110, 1, "collect", "从公共库收藏", "牛顿第一定律又称为____定律。", "惯性", "牛顿第一定律描述物体在不受外力时保持静止或匀速直线运动。", 1, 2, "物理", 4, "选择题"),
            (305, 2, 111, 2, "import", nil, "水的化学式是____。", "H₂O", "水由两个氢原子和一个氧原子组成。", 1, 3, "化学", 7, "选择题"),
            (306, 2, 112, 1, "import", "配平方程式", "配平：Fe+HCl=FeCl₂+H₂", "Fe+2HCl=FeCl₂+H₂", "铁与盐酸反应生成氯化亚铁和氢气，氢原子配平为 2。", 2, 3, "化学", 8, "填空题"),
        ]
        for r in rows {
            try db.insertPrivateWrong(
                id: r.0, userId: r.1, questionId: r.2, wrongCount: r.3, source: r.4, personalNote: r.5,
                title: r.6, answer: r.7, analysis: r.8, difficulty: r.9,
                subjectId: r.10, subjectName: r.11, typeId: r.12, typeName: r.13, createdAt: nil
            )
        }
    }
}
