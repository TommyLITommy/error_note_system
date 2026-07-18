import Foundation
import SQLite3

/// SQLite 本地库，对应 Android Room + ErrorNoteDao
final class LocalDatabase {
    static let shared: LocalDatabase = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let path = dir.appendingPathComponent("error_note.db").path
        return LocalDatabase(path: path)
    }()

    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "com.errornote.localdb", qos: .userInitiated)

    private init(path: String) {
        queue.sync {
            if sqlite3_open(path, &db) != SQLITE_OK {
                fatalError("无法打开数据库")
            }
            createTables()
        }
    }

    deinit { sqlite3_close(db) }

    func perform<T>(_ block: () throws -> T) rethrows -> T {
        try queue.sync { try block() }
    }

    private func createTables() {
        let sql = """
        CREATE TABLE IF NOT EXISTS subjects (
            id INTEGER PRIMARY KEY, name TEXT NOT NULL, icon TEXT,
            sort_order INTEGER NOT NULL, created_at TEXT
        );
        CREATE TABLE IF NOT EXISTS question_types (
            id INTEGER PRIMARY KEY, subject_id INTEGER NOT NULL, name TEXT NOT NULL,
            description TEXT, sort_order INTEGER NOT NULL, created_at TEXT, question_count INTEGER DEFAULT 0,
            user_id INTEGER
        );
        CREATE TABLE IF NOT EXISTS public_wrongs (
            id INTEGER PRIMARY KEY, question_id INTEGER NOT NULL,
            total_wrong_count INTEGER NOT NULL, total_collect_count INTEGER NOT NULL,
            title TEXT NOT NULL, answer TEXT, analysis TEXT, difficulty INTEGER NOT NULL,
            subject_id INTEGER NOT NULL, subject_name TEXT, question_type_id INTEGER NOT NULL,
            question_type_name TEXT, created_at TEXT
        );
        CREATE TABLE IF NOT EXISTS private_wrongs (
            id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL, question_id INTEGER NOT NULL,
            wrong_count INTEGER NOT NULL, source TEXT NOT NULL, personal_note TEXT,
            title TEXT NOT NULL, answer TEXT, analysis TEXT, difficulty INTEGER NOT NULL,
            subject_id INTEGER NOT NULL, subject_name TEXT, question_type_id INTEGER NOT NULL,
            question_type_name TEXT, created_at TEXT
        );
        """
        _ = exec(sql)
        ensureQuestionTypesUserIdColumn()
    }

    /// 已有库补列 user_id
    private func ensureQuestionTypesUserIdColumn() {
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "PRAGMA table_info(question_types)", -1, &stmt, nil) == SQLITE_OK {
            var hasUserId = false
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let name = sqlite3_column_text(stmt, 1) {
                    if String(cString: name) == "user_id" { hasUserId = true }
                }
            }
            sqlite3_finalize(stmt)
            if !hasUserId {
                _ = exec("ALTER TABLE question_types ADD COLUMN user_id INTEGER")
            }
        }
    }

    func subjectCount() throws -> Int { try scalarInt("SELECT COUNT(*) FROM subjects") ?? 0 }

    func getAllSubjects() throws -> [Subject] {
        try querySubjects("SELECT id, name, icon, sort_order, created_at FROM subjects ORDER BY sort_order")
    }

    func replaceSubjects(_ subjects: [Subject]) throws {
        _ = exec("DELETE FROM subjects")
        for s in subjects {
            try insertSubject(id: s.id, name: s.name, icon: s.icon, sortOrder: s.sort_order, createdAt: s.created_at)
        }
    }

    func insertSubject(id: Int, name: String, icon: String?, sortOrder: Int, createdAt: String? = nil) throws {
        try run("INSERT OR REPLACE INTO subjects (id, name, icon, sort_order, created_at) VALUES (?,?,?,?,?)",
                [id, name, icon, sortOrder, createdAt])
    }

    func getQuestionTypes(subjectId: Int) throws -> [QuestionType] {
        try queryTypes(
            "SELECT id, subject_id, name, description, sort_order, created_at, question_count, user_id FROM question_types WHERE subject_id = ? ORDER BY sort_order, id",
            [subjectId])
    }

    func replaceQuestionTypes(subjectId: Int, types: [QuestionType]) throws {
        try run("DELETE FROM question_types WHERE subject_id = ?", [subjectId])
        for t in types {
            try insertQuestionType(
                id: t.id, subjectId: t.subject_id, name: t.name, description: t.description,
                sortOrder: t.sort_order, questionCount: t.question_count ?? 0, createdAt: t.created_at,
                userId: t.user_id
            )
        }
    }

    func insertQuestionType(id: Int, subjectId: Int, name: String, description: String?, sortOrder: Int,
                            questionCount: Int = 0, createdAt: String? = nil, userId: Int? = nil) throws {
        try run(
            "INSERT OR REPLACE INTO question_types (id, subject_id, name, description, sort_order, created_at, question_count, user_id) VALUES (?,?,?,?,?,?,?,?)",
            [id, subjectId, name, description, sortOrder, createdAt, questionCount, userId])
    }

    func countPublicWrongs(subjectId: Int?, typeId: Int?) throws -> Int {
        let (sql, args) = wrongFilterSQL(base: "SELECT COUNT(*) FROM public_wrongs WHERE 1=1", subjectId: subjectId, typeId: typeId)
        return try scalarInt(sql, args) ?? 0
    }

    func countPrivateWrongs(userId: Int, subjectId: Int?, typeId: Int?) throws -> Int {
        var (sql, args) = wrongFilterSQL(base: "SELECT COUNT(*) FROM private_wrongs WHERE user_id = ?", subjectId: subjectId, typeId: typeId)
        args.insert(userId, at: 0)
        return try scalarInt(sql, args) ?? 0
    }

    func queryPublicWrongs(subjectId: Int?, typeId: Int?, skip: Int, limit: Int) throws -> [PublicWrongBank] {
        var (sql, args) = wrongFilterSQL(
            base: "SELECT id, question_id, total_wrong_count, total_collect_count, title, answer, analysis, difficulty, subject_name, question_type_name, created_at FROM public_wrongs WHERE 1=1",
            subjectId: subjectId, typeId: typeId)
        sql += " ORDER BY id DESC LIMIT ? OFFSET ?"
        args.append(contentsOf: [limit, skip])
        return try queryPublic(sql, args)
    }

    func queryPrivateWrongs(userId: Int, subjectId: Int?, typeId: Int?, skip: Int, limit: Int) throws -> [UserPrivateWrong] {
        var (sql, args) = wrongFilterSQL(
            base: "SELECT id, user_id, question_id, wrong_count, source, personal_note, title, answer, analysis, difficulty, subject_name, question_type_name, created_at FROM private_wrongs WHERE user_id = ?",
            subjectId: subjectId, typeId: typeId)
        args.insert(userId, at: 0)
        sql += " ORDER BY id DESC LIMIT ? OFFSET ?"
        args.append(contentsOf: [limit, skip])
        return try queryPrivate(sql, args)
    }

    func queryPublicForExport(subjectId: Int, typeId: Int?, limit: Int) throws -> [ExportRow] {
        var (sql, args) = exportFilterSQL(
            base: "SELECT question_id, title, answer, analysis, subject_name, question_type_name, difficulty FROM public_wrongs WHERE subject_id = ?",
            subjectId: subjectId, typeId: typeId)
        sql += " ORDER BY id DESC LIMIT ?"
        args.append(limit)
        return try queryExport(sql, args)
    }

    func queryPrivateForExport(userId: Int, subjectId: Int, typeId: Int?, limit: Int) throws -> [ExportRow] {
        var (sql, args) = exportFilterSQL(
            base: "SELECT question_id, title, answer, analysis, subject_name, question_type_name, difficulty FROM private_wrongs WHERE user_id = ? AND subject_id = ?",
            subjectId: subjectId, typeId: typeId, prefixArgs: [userId])
        sql += " ORDER BY id DESC LIMIT ?"
        args.append(limit)
        return try queryExport(sql, args)
    }

    func insertPublicWrong(id: Int, questionId: Int, totalWrong: Int, totalCollect: Int, title: String,
                           answer: String?, analysis: String?, difficulty: Int, subjectId: Int, subjectName: String?,
                           typeId: Int, typeName: String?, createdAt: String?) throws {
        try run(
            """
            INSERT OR REPLACE INTO public_wrongs VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)
            """,
            [id, questionId, totalWrong, totalCollect, title, answer, analysis, difficulty, subjectId, subjectName, typeId, typeName, createdAt])
    }

    func insertPrivateWrong(id: Int, userId: Int, questionId: Int, wrongCount: Int, source: String, personalNote: String?,
                            title: String, answer: String?, analysis: String?, difficulty: Int, subjectId: Int,
                            subjectName: String?, typeId: Int, typeName: String?, createdAt: String?) throws {
        try run(
            """
            INSERT OR REPLACE INTO private_wrongs VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
            """,
            [id, userId, questionId, wrongCount, source, personalNote, title, answer, analysis, difficulty, subjectId, subjectName, typeId, typeName, createdAt])
    }

    func deletePublicWrong(id: Int) throws { try run("DELETE FROM public_wrongs WHERE id = ?", [id]) }
    func deletePrivateWrong(id: Int) throws { try run("DELETE FROM private_wrongs WHERE id = ?", [id]) }

    func getPrivateByQuestionId(userId: Int, questionId: Int) throws -> PrivateWrongRow? {
        try queryPrivateRows(
            "SELECT id, user_id, question_id, wrong_count, source, personal_note, title, answer, analysis, difficulty, subject_id, subject_name, question_type_id, question_type_name, created_at FROM private_wrongs WHERE user_id = ? AND question_id = ? LIMIT 1",
            [userId, questionId]).first
    }

    func getPublicByQuestionId(_ questionId: Int) throws -> PublicWrongFullRow? {
        try queryPublicFull(
            "SELECT id, question_id, total_wrong_count, total_collect_count, title, answer, analysis, difficulty, subject_id, subject_name, question_type_id, question_type_name, created_at FROM public_wrongs WHERE question_id = ? LIMIT 1",
            [questionId]).first
    }

    func maxPrivateWrongId() throws -> Int { try scalarInt("SELECT COALESCE(MAX(id), 0) FROM private_wrongs") ?? 0 }
    func maxPublicWrongId() throws -> Int { try scalarInt("SELECT COALESCE(MAX(id), 0) FROM public_wrongs") ?? 0 }
    func maxQuestionId() throws -> Int {
        max(try scalarInt("SELECT COALESCE(MAX(question_id), 100) FROM public_wrongs") ?? 100,
            try scalarInt("SELECT COALESCE(MAX(question_id), 100) FROM private_wrongs") ?? 100)
    }

    // MARK: - internals

    private func wrongFilterSQL(base: String, subjectId: Int?, typeId: Int?) -> (String, [Any?]) {
        var sql = base
        var args: [Any?] = []
        if base.contains("user_id = ?") { /* userId added by caller */ }
        if let subjectId {
            if base.contains("subject_id = ?") {
                args.append(subjectId)
            } else {
                sql += " AND subject_id = ?"; args.append(subjectId)
            }
        }
        if let typeId { sql += " AND question_type_id = ?"; args.append(typeId) }
        return (sql, args)
    }

    private func exportFilterSQL(base: String, subjectId: Int, typeId: Int?, prefixArgs: [Any?] = []) -> (String, [Any?]) {
        var args = prefixArgs
        args.append(subjectId)
        var sql = base
        if let typeId { sql += " AND question_type_id = ?"; args.append(typeId) }
        return (sql, args)
    }

    private func exec(_ sql: String) -> Bool {
        sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK
    }

    private func run(_ sql: String, _ args: [Any?]) throws {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw dbError() }
        defer { sqlite3_finalize(stmt) }
        try bind(args, to: stmt)
        guard sqlite3_step(stmt) == SQLITE_DONE else { throw dbError() }
    }

    private func scalarInt(_ sql: String, _ args: [Any?] = []) throws -> Int? {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw dbError() }
        defer { sqlite3_finalize(stmt) }
        try bind(args, to: stmt)
        guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
        return Int(sqlite3_column_int(stmt, 0))
    }

    private func bind(_ args: [Any?], to stmt: OpaquePointer?) throws {
        for (i, arg) in args.enumerated() {
            let idx = Int32(i + 1)
            switch arg {
            case nil: sqlite3_bind_null(stmt, idx)
            case let v as Int: sqlite3_bind_int(stmt, idx, Int32(v))
            case let v as String:
                sqlite3_bind_text(stmt, idx, (v as NSString).utf8String, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            default: sqlite3_bind_null(stmt, idx)
            }
        }
    }

    private func dbError() -> ApiError { ApiError(message: String(cString: sqlite3_errmsg(db))) }

    private func colString(_ stmt: OpaquePointer?, _ i: Int32) -> String? {
        guard let c = sqlite3_column_text(stmt, i) else { return nil }
        return String(cString: c)
    }

    private func querySubjects(_ sql: String, _ args: [Any?] = []) throws -> [Subject] {
        var result: [Subject] = []
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw dbError() }
        defer { sqlite3_finalize(stmt) }
        try bind(args, to: stmt)
        while sqlite3_step(stmt) == SQLITE_ROW {
            result.append(Subject(id: Int(sqlite3_column_int(stmt, 0)), name: colString(stmt, 1) ?? "",
                            icon: colString(stmt, 2), sort_order: Int(sqlite3_column_int(stmt, 3)),
                            created_at: colString(stmt, 4)))
        }
        return result
    }

    private func queryTypes(_ sql: String, _ args: [Any?]) throws -> [QuestionType] {
        var result: [QuestionType] = []
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw dbError() }
        defer { sqlite3_finalize(stmt) }
        try bind(args, to: stmt)
        while sqlite3_step(stmt) == SQLITE_ROW {
            let userId: Int? = sqlite3_column_type(stmt, 7) == SQLITE_NULL ? nil : Int(sqlite3_column_int(stmt, 7))
            result.append(QuestionType(
                id: Int(sqlite3_column_int(stmt, 0)),
                subject_id: Int(sqlite3_column_int(stmt, 1)),
                name: colString(stmt, 2) ?? "",
                description: colString(stmt, 3),
                sort_order: Int(sqlite3_column_int(stmt, 4)),
                created_at: colString(stmt, 5),
                question_count: Int(sqlite3_column_int(stmt, 6)),
                user_id: userId,
                is_custom: userId != nil
            ))
        }
        return result
    }

    private func queryPublic(_ sql: String, _ args: [Any?]) throws -> [PublicWrongBank] {
        var result: [PublicWrongBank] = []
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw dbError() }
        defer { sqlite3_finalize(stmt) }
        try bind(args, to: stmt)
        while sqlite3_step(stmt) == SQLITE_ROW {
            result.append(PublicWrongBank(
                id: Int(sqlite3_column_int(stmt, 0)), question_id: Int(sqlite3_column_int(stmt, 1)),
                total_wrong_count: Int(sqlite3_column_int(stmt, 2)), total_collect_count: Int(sqlite3_column_int(stmt, 3)),
                title: colString(stmt, 4) ?? "", answer: colString(stmt, 5), analysis: colString(stmt, 6),
                difficulty: Int(sqlite3_column_int(stmt, 7)), subject_name: colString(stmt, 8),
                question_type_name: colString(stmt, 9), created_at: colString(stmt, 10)))
        }
        return result
    }

    private func queryPrivate(_ sql: String, _ args: [Any?]) throws -> [UserPrivateWrong] {
        var result: [UserPrivateWrong] = []
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw dbError() }
        defer { sqlite3_finalize(stmt) }
        try bind(args, to: stmt)
        while sqlite3_step(stmt) == SQLITE_ROW {
            result.append(UserPrivateWrong(
                id: Int(sqlite3_column_int(stmt, 0)), user_id: Int(sqlite3_column_int(stmt, 1)),
                question_id: Int(sqlite3_column_int(stmt, 2)), wrong_count: Int(sqlite3_column_int(stmt, 3)),
                source: colString(stmt, 4) ?? "import", personal_note: colString(stmt, 5),
                title: colString(stmt, 6) ?? "", answer: colString(stmt, 7), analysis: colString(stmt, 8),
                difficulty: Int(sqlite3_column_int(stmt, 9)), subject_name: colString(stmt, 10),
                question_type_name: colString(stmt, 11), created_at: colString(stmt, 12)))
        }
        return result
    }

    private func queryPrivateRows(_ sql: String, _ args: [Any?]) throws -> [PrivateWrongRow] {
        var result: [PrivateWrongRow] = []
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw dbError() }
        defer { sqlite3_finalize(stmt) }
        try bind(args, to: stmt)
        while sqlite3_step(stmt) == SQLITE_ROW {
            result.append(PrivateWrongRow(
                id: Int(sqlite3_column_int(stmt, 0)), userId: Int(sqlite3_column_int(stmt, 1)),
                questionId: Int(sqlite3_column_int(stmt, 2)), wrongCount: Int(sqlite3_column_int(stmt, 3)),
                source: colString(stmt, 4) ?? "import", personalNote: colString(stmt, 5),
                title: colString(stmt, 6) ?? "", answer: colString(stmt, 7), analysis: colString(stmt, 8),
                difficulty: Int(sqlite3_column_int(stmt, 9)), subjectId: Int(sqlite3_column_int(stmt, 10)),
                subjectName: colString(stmt, 11), typeId: Int(sqlite3_column_int(stmt, 12)),
                typeName: colString(stmt, 13), createdAt: colString(stmt, 14)))
        }
        return result
    }

    private func queryPublicFull(_ sql: String, _ args: [Any?]) throws -> [PublicWrongFullRow] {
        var result: [PublicWrongFullRow] = []
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw dbError() }
        defer { sqlite3_finalize(stmt) }
        try bind(args, to: stmt)
        while sqlite3_step(stmt) == SQLITE_ROW {
            result.append(PublicWrongFullRow(
                id: Int(sqlite3_column_int(stmt, 0)), questionId: Int(sqlite3_column_int(stmt, 1)),
                totalWrong: Int(sqlite3_column_int(stmt, 2)), totalCollect: Int(sqlite3_column_int(stmt, 3)),
                title: colString(stmt, 4) ?? "", answer: colString(stmt, 5), analysis: colString(stmt, 6),
                difficulty: Int(sqlite3_column_int(stmt, 7)), subjectId: Int(sqlite3_column_int(stmt, 8)),
                subjectName: colString(stmt, 9), typeId: Int(sqlite3_column_int(stmt, 10)),
                typeName: colString(stmt, 11), createdAt: colString(stmt, 12)))
        }
        return result
    }

    private func queryExport(_ sql: String, _ args: [Any?]) throws -> [ExportRow] {
        var result: [ExportRow] = []
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw dbError() }
        defer { sqlite3_finalize(stmt) }
        try bind(args, to: stmt)
        while sqlite3_step(stmt) == SQLITE_ROW {
            result.append(ExportRow(
                questionId: Int(sqlite3_column_int(stmt, 0)), title: colString(stmt, 1) ?? "",
                answer: colString(stmt, 2), analysis: colString(stmt, 3), subjectName: colString(stmt, 4),
                typeName: colString(stmt, 5), difficulty: Int(sqlite3_column_int(stmt, 6))))
        }
        return result
    }
}

struct PrivateWrongRow {
    let id: Int; let userId: Int; let questionId: Int; let wrongCount: Int; let source: String
    let personalNote: String?; let title: String; let answer: String?; let analysis: String?
    let difficulty: Int; let subjectId: Int; let subjectName: String?; let typeId: Int
    let typeName: String?; let createdAt: String?
}

struct PublicWrongFullRow {
    let id: Int; let questionId: Int; let totalWrong: Int; let totalCollect: Int
    let title: String; let answer: String?; let analysis: String?; let difficulty: Int
    let subjectId: Int; let subjectName: String?; let typeId: Int; let typeName: String?; let createdAt: String?
}

struct ExportRow {
    let questionId: Int; let title: String; let answer: String?; let analysis: String?
    let subjectName: String?; let typeName: String?; let difficulty: Int
}

struct ExportItem {
    let title: String; let answer: String?; let analysis: String?
    let subjectName: String?; let typeName: String?; let difficulty: Int
}
