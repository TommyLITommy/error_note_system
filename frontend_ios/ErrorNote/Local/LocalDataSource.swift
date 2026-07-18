import Foundation

/// 本地数据读写，对应 Android LocalDataSource
final class LocalDataSource {
    static let shared = LocalDataSource()
    private let db = LocalDatabase.shared
    private init() {}

    func ensureSeeded() {
        db.perform {
            try? LocalSeedData.seedIfEmpty(db: db)
        }
    }

    func getSubjects() -> [Subject] {
        (try? db.perform { try db.getAllSubjects() }) ?? []
    }

    func replaceSubjects(_ subjects: [Subject]) {
        try? db.perform { try db.replaceSubjects(subjects) }
    }

    func replaceQuestionTypes(subjectId: Int, types: [QuestionType]) {
        try? db.perform { try db.replaceQuestionTypes(subjectId: subjectId, types: types) }
    }

    func getQuestionTypesWithLocalCounts(subjectId: Int, userId: Int) -> [QuestionType] {
        (try? db.perform {
            try db.getQuestionTypes(subjectId: subjectId).map { type in
                let pub = try db.countPublicWrongs(subjectId: subjectId, typeId: type.id)
                let priv = try db.countPrivateWrongs(userId: userId, subjectId: subjectId, typeId: type.id)
                return QuestionType(
                    id: type.id, subject_id: type.subject_id, name: type.name,
                    description: type.description, sort_order: type.sort_order,
                    created_at: type.created_at, question_count: pub + priv,
                    user_id: type.user_id, is_custom: type.isCustom
                )
            }
        }) ?? []
    }

    func getPublicWrongList(subjectId: Int?, typeId: Int?, skip: Int, limit: Int) -> ([PublicWrongBank], Int) {
        (try? db.perform {
            let total = try db.countPublicWrongs(subjectId: subjectId, typeId: typeId)
            let list = try db.queryPublicWrongs(subjectId: subjectId, typeId: typeId, skip: skip, limit: limit)
            return (list, total)
        }) ?? ([], 0)
    }

    func getPrivateWrongList(userId: Int, subjectId: Int?, typeId: Int?, skip: Int, limit: Int) -> ([UserPrivateWrong], Int) {
        (try? db.perform {
            let total = try db.countPrivateWrongs(userId: userId, subjectId: subjectId, typeId: typeId)
            let list = try db.queryPrivateWrongs(userId: userId, subjectId: subjectId, typeId: typeId, skip: skip, limit: limit)
            return (list, total)
        }) ?? ([], 0)
    }

    func upsertPublicFromRemote(_ wrongs: [PublicWrongBank]) {
        try? db.perform {
            for w in wrongs {
                try db.insertPublicWrong(
                    id: w.id, questionId: w.question_id, totalWrong: w.total_wrong_count,
                    totalCollect: w.total_collect_count, title: w.title, answer: w.answer,
                    analysis: w.analysis, difficulty: w.difficulty,
                    subjectId: inferSubjectId(w.subject_name), subjectName: w.subject_name,
                    typeId: inferTypeId(w.question_type_name), typeName: w.question_type_name,
                    createdAt: w.created_at
                )
            }
        }
    }

    func upsertPrivateFromRemote(_ wrongs: [UserPrivateWrong]) {
        try? db.perform {
            for w in wrongs {
                try db.insertPrivateWrong(
                    id: w.id, userId: w.user_id, questionId: w.question_id, wrongCount: w.wrong_count,
                    source: w.source, personalNote: w.personal_note, title: w.title, answer: w.answer,
                    analysis: w.analysis, difficulty: w.difficulty,
                    subjectId: inferSubjectId(w.subject_name), subjectName: w.subject_name,
                    typeId: inferTypeId(w.question_type_name), typeName: w.question_type_name,
                    createdAt: w.created_at
                )
            }
        }
    }

    func addPrivateWrong(_ body: AddPrivateWrongBody, userId: Int) throws {
        try db.perform {
            let subjects = try db.getAllSubjects()
            let types = try db.getQuestionTypes(subjectId: body.subject_id)
            let subject = subjects.first { $0.id == body.subject_id }
            let type = types.first { $0.id == body.question_type_id }
            let questionId = try db.maxQuestionId() + 1
            let wrongId = try db.maxPrivateWrongId() + 1
            try db.insertPrivateWrong(
                id: wrongId, userId: userId, questionId: questionId, wrongCount: 1, source: "import",
                personalNote: body.personal_note, title: body.title, answer: body.answer,
                analysis: body.analysis, difficulty: body.difficulty,
                subjectId: body.subject_id, subjectName: subject?.name,
                typeId: body.question_type_id, typeName: type?.name, createdAt: nowIso()
            )
        }
    }

    func batchAddPrivateWrong(_ body: BatchAddPrivateWrongBody, userId: Int) throws -> Int {
        var count = 0
        for item in body.items {
            try addPrivateWrong(AddPrivateWrongBody(
                subject_id: body.subject_id, question_type_id: body.question_type_id,
                title: item.title, answer: item.answer, analysis: item.analysis,
                difficulty: body.difficulty, personal_note: item.personal_note
            ), userId: userId)
            count += 1
        }
        return count
    }

    func deletePrivateWrong(_ wrongId: Int) throws {
        try db.perform { try db.deletePrivateWrong(id: wrongId) }
    }

    func deletePublicWrong(_ wrongId: Int) throws {
        try db.perform { try db.deletePublicWrong(id: wrongId) }
    }

    func contributeToPublic(questionId: Int, userId: Int) throws {
        try db.perform {
            guard let priv = try db.getPrivateByQuestionId(userId: userId, questionId: questionId) else {
                throw ApiError(message: "未找到对应个人错题")
            }
            if let existing = try db.getPublicByQuestionId(questionId) {
                try db.insertPublicWrong(
                    id: existing.id, questionId: existing.questionId,
                    totalWrong: existing.totalWrong + 1, totalCollect: existing.totalCollect,
                    title: existing.title, answer: existing.answer, analysis: existing.analysis,
                    difficulty: existing.difficulty, subjectId: existing.subjectId,
                    subjectName: existing.subjectName, typeId: existing.typeId,
                    typeName: existing.typeName, createdAt: existing.createdAt
                )
            } else {
                let id = try db.maxPublicWrongId() + 1
                try db.insertPublicWrong(
                    id: id, questionId: questionId, totalWrong: priv.wrongCount, totalCollect: 0,
                    title: priv.title, answer: priv.answer, analysis: priv.analysis,
                    difficulty: priv.difficulty, subjectId: priv.subjectId,
                    subjectName: priv.subjectName, typeId: priv.typeId,
                    typeName: priv.typeName, createdAt: nowIso()
                )
            }
        }
    }

    func collectToPrivate(questionId: Int, userId: Int, note: String?) throws {
        try db.perform {
            if try db.getPrivateByQuestionId(userId: userId, questionId: questionId) != nil {
                throw ApiError(message: "该题已在个人错题库中")
            }
            guard let pub = try db.getPublicByQuestionId(questionId) else {
                throw ApiError(message: "未找到对应公共错题")
            }
            let id = try db.maxPrivateWrongId() + 1
            try db.insertPrivateWrong(
                id: id, userId: userId, questionId: questionId, wrongCount: 1, source: "collect",
                personalNote: note, title: pub.title, answer: pub.answer, analysis: pub.analysis,
                difficulty: pub.difficulty, subjectId: pub.subjectId, subjectName: pub.subjectName,
                typeId: pub.typeId, typeName: pub.typeName, createdAt: nowIso()
            )
            try db.insertPublicWrong(
                id: pub.id, questionId: pub.questionId, totalWrong: pub.totalWrong,
                totalCollect: pub.totalCollect + 1, title: pub.title, answer: pub.answer,
                analysis: pub.analysis, difficulty: pub.difficulty, subjectId: pub.subjectId,
                subjectName: pub.subjectName, typeId: pub.typeId, typeName: pub.typeName,
                createdAt: pub.createdAt
            )
        }
    }

    func collectExportItems(userId: Int, isAdmin: Bool, params: ExportPdfParams) -> [ExportItem] {
        (try? db.perform {
            let typeId = params.question_type_id
            let limit = 500
            var privateRows: [ExportRow] = []
            if !isAdmin && (params.source == "private" || params.source == "mixed") {
                privateRows = try db.queryPrivateForExport(userId: userId, subjectId: params.subject_id, typeId: typeId, limit: limit)
            }
            var publicRows: [ExportRow] = []
            if params.source == "public" || params.source == "mixed" || isAdmin {
                publicRows = try db.queryPublicForExport(subjectId: params.subject_id, typeId: typeId, limit: limit)
            }
            var map: [Int: ExportItem] = [:]
            for r in privateRows {
                map[r.questionId] = ExportItem(title: r.title, answer: r.answer, analysis: r.analysis,
                                               subjectName: r.subjectName, typeName: r.typeName, difficulty: r.difficulty)
            }
            for r in publicRows where map[r.questionId] == nil {
                map[r.questionId] = ExportItem(title: r.title, answer: r.answer, analysis: r.analysis,
                                               subjectName: r.subjectName, typeName: r.typeName, difficulty: r.difficulty)
            }
            var items = Array(map.values)
            if params.shuffle { items.shuffle() }
            return Array(items.prefix(max(1, min(50, params.count))))
        }) ?? []
    }

    private func inferSubjectId(_ name: String?) -> Int {
        switch name {
        case "数学": return 1
        case "物理": return 2
        case "化学": return 3
        default: return 1
        }
    }

    private func inferTypeId(_ name: String?) -> Int { 1 }

    private func nowIso() -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.string(from: Date())
    }
}
