import Foundation

/// 记住导入错题时上次选择的科目、题型、难度
enum AddQuestionPrefStore {
    private static let subjectKey = "add_last_subject_id"
    private static let typeKey = "add_last_question_type_id"
    private static let difficultyKey = "add_last_difficulty"

    struct Saved {
        var subjectId: Int?
        var questionTypeId: Int?
        var difficulty: Int = 3
    }

    static func load() -> Saved {
        let d = UserDefaults.standard
        return Saved(
            subjectId: d.object(forKey: subjectKey) as? Int,
            questionTypeId: d.object(forKey: typeKey) as? Int,
            difficulty: d.object(forKey: difficultyKey) as? Int ?? 3
        )
    }

    static func save(subjectId: Int, questionTypeId: Int, difficulty: Int) {
        let d = UserDefaults.standard
        d.set(subjectId, forKey: subjectKey)
        d.set(questionTypeId, forKey: typeKey)
        d.set(difficulty, forKey: difficultyKey)
    }
}
