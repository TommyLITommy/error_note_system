import Foundation

/**
 * 数据仓库：在线同步 + 离线本地 SQLite（与 Android ErrorNoteRepository 一致）
 * 读：可选远程同步 → 始终读本地
 * 写：先写本地 → 联网时再同步远程
 */
final class ErrorNoteRepository {
    static let shared = ErrorNoteRepository()
    private let client = APIClient.shared
    private let local = LocalDataSource.shared

    private init() {
        local.ensureSeeded()
    }

    private func currentUserId() -> Int {
        UserTokenMapper.userId(from: client.authToken)
    }

    // MARK: - 认证

    func getMe() async throws -> CurrentUser {
        if await NetworkHelper.isBackendAvailable() {
            do {
                let res: ApiResponse<UserData> = try await client.get("auth/me")
                return try res.unwrap().user
            } catch { /* fall through */ }
        }
        return UserTokenMapper.currentUser(from: client.authToken)
    }

    // MARK: - 科目与题型

    func getSubjects() async throws -> [Subject] {
        await syncSubjectsFromRemoteIfAvailable()
        return local.getSubjects()
    }

    func getQuestionTypes(subjectId: Int) async throws -> [QuestionType] {
        await syncQuestionTypesFromRemoteIfAvailable(subjectId: subjectId)
        return local.getQuestionTypesWithLocalCounts(subjectId: subjectId, userId: currentUserId())
    }

    func createQuestionType(subjectId: Int, name: String, description: String? = nil) async throws -> QuestionType {
        guard await NetworkHelper.isBackendAvailable() else {
            throw ApiError(message: "管理题型需要联网")
        }
        let res: ApiResponse<QuestionTypeData> = try await client.post(
            "questions/subjects/\(subjectId)/types",
            body: QuestionTypeCreateBody(name: name, description: description)
        )
        let qt = try res.unwrap().question_type
        await syncQuestionTypesFromRemoteIfAvailable(subjectId: subjectId)
        return qt
    }

    func updateQuestionType(typeId: Int, subjectId: Int, name: String) async throws {
        guard await NetworkHelper.isBackendAvailable() else {
            throw ApiError(message: "管理题型需要联网")
        }
        let res: ApiResponse<QuestionTypeData> = try await client.put(
            "questions/question-types/\(typeId)",
            body: QuestionTypeUpdateBody(name: name, description: nil)
        )
        _ = try res.unwrap()
        await syncQuestionTypesFromRemoteIfAvailable(subjectId: subjectId)
    }

    func deleteQuestionType(typeId: Int, subjectId: Int) async throws {
        guard await NetworkHelper.isBackendAvailable() else {
            throw ApiError(message: "管理题型需要联网")
        }
        let res: ApiResponse<EmptyData> = try await client.delete("questions/question-types/\(typeId)")
        if res.code != 200 { throw ApiError(message: res.message) }
        await syncQuestionTypesFromRemoteIfAvailable(subjectId: subjectId)
    }

    // MARK: - 公共错题

    func getPublicWrongList(subjectId: Int?, questionTypeId: Int?, skip: Int, limit: Int) async throws -> (list: [PublicWrongBank], total: Int) {
        await syncPublicWrongsFromRemoteIfAvailable(subjectId: subjectId, questionTypeId: questionTypeId, skip: skip, limit: limit)
        return local.getPublicWrongList(subjectId: subjectId, typeId: questionTypeId, skip: skip, limit: limit)
    }

    func contributeToPublic(questionId: Int) async throws {
        try local.contributeToPublic(questionId: questionId, userId: currentUserId())
        if await NetworkHelper.isBackendAvailable() {
            _ = try? await client.post("questions/contribute-to-public", body: QuestionIdBody(question_id: questionId)) as ApiResponse<EmptyData?>
        }
    }

    func deletePublicWrong(wrongId: Int) async throws {
        try local.deletePublicWrong(wrongId)
        if await NetworkHelper.isBackendAvailable() {
            _ = try? await client.delete("questions/public-wrong/\(wrongId)")
        }
    }

    // MARK: - 个人错题

    func getPrivateWrongList(subjectId: Int?, questionTypeId: Int?, skip: Int, limit: Int) async throws -> (list: [UserPrivateWrong], total: Int) {
        await syncPrivateWrongsFromRemoteIfAvailable(subjectId: subjectId, questionTypeId: questionTypeId, skip: skip, limit: limit)
        return local.getPrivateWrongList(userId: currentUserId(), subjectId: subjectId, typeId: questionTypeId, skip: skip, limit: limit)
    }

    func collectToPrivate(questionId: Int, note: String? = nil) async throws {
        try local.collectToPrivate(questionId: questionId, userId: currentUserId(), note: note)
        if await NetworkHelper.isBackendAvailable() {
            _ = try? await client.post("questions/collect-to-private", body: CollectToPrivateBody(question_id: questionId, personal_note: note)) as ApiResponse<EmptyData?>
        }
    }

    func deletePrivateWrong(wrongId: Int) async throws {
        try local.deletePrivateWrong(wrongId)
        if await NetworkHelper.isBackendAvailable() {
            _ = try? await client.delete("questions/private-wrong/\(wrongId)")
        }
    }

    func addPrivateWrong(_ body: AddPrivateWrongBody) async throws {
        try local.addPrivateWrong(body, userId: currentUserId())
        if await NetworkHelper.isBackendAvailable() {
            _ = try? await client.post("questions/add-private-wrong", body: body) as ApiResponse<EmptyData?>
        }
    }

    func batchAddPrivateWrong(_ body: BatchAddPrivateWrongBody) async throws -> String {
        let count = try local.batchAddPrivateWrong(body, userId: currentUserId())
        if await NetworkHelper.isBackendAvailable() {
            _ = try? await client.post("questions/batch-add-private-wrong", body: body) as ApiResponse<[String: Int]?>
        }
        return "成功导入 \(count) 题"
    }

    // MARK: - PDF 导出

    func exportPdf(_ params: ExportPdfParams, isAdmin: Bool) async throws -> Data {
        if await NetworkHelper.isBackendAvailable() {
            do {
                let data = try await client.downloadPdf(params)
                return data
            } catch { /* fallback local */ }
        }
        let subjectName = local.getSubjects().first { $0.id == params.subject_id }?.name ?? "错题"
        let items = local.collectExportItems(userId: currentUserId(), isAdmin: isAdmin, params: params)
        guard !items.isEmpty else { throw ApiError(message: "没有可导出的错题") }
        return try LocalPdfExporter.export(subjectName: subjectName, items: items)
    }

    // MARK: - 远程同步

    private func syncSubjectsFromRemoteIfAvailable() async {
        guard await NetworkHelper.isBackendAvailable() else { return }
        do {
            let res: ApiResponse<SubjectsData> = try await client.get("questions/subjects")
            let subjects = try res.unwrap().subjects
            if !subjects.isEmpty { local.replaceSubjects(subjects) }
        } catch { }
    }

    private func syncQuestionTypesFromRemoteIfAvailable(subjectId: Int) async {
        guard await NetworkHelper.isBackendAvailable() else { return }
        do {
            let res: ApiResponse<QuestionTypesData> = try await client.get("questions/subjects/\(subjectId)/types")
            let types = try res.unwrap().question_types
            if !types.isEmpty { local.replaceQuestionTypes(subjectId: subjectId, types: types) }
        } catch { }
    }

    private func syncPublicWrongsFromRemoteIfAvailable(subjectId: Int?, questionTypeId: Int?, skip: Int, limit: Int) async {
        guard await NetworkHelper.isBackendAvailable() else { return }
        do {
            var query: [String: String] = ["skip": "\(skip)", "limit": "\(limit)"]
            if let subjectId { query["subject_id"] = "\(subjectId)" }
            if let questionTypeId, questionTypeId > 0 { query["question_type_id"] = "\(questionTypeId)" }
            let res: ApiResponse<PublicWrongListData> = try await client.get("questions/public-wrong", query: query)
            local.upsertPublicFromRemote(try res.unwrap().public_wrongs)
        } catch { }
    }

    private func syncPrivateWrongsFromRemoteIfAvailable(subjectId: Int?, questionTypeId: Int?, skip: Int, limit: Int) async {
        guard await NetworkHelper.isBackendAvailable() else { return }
        do {
            var query: [String: String] = ["skip": "\(skip)", "limit": "\(limit)"]
            if let subjectId { query["subject_id"] = "\(subjectId)" }
            if let questionTypeId, questionTypeId > 0 { query["question_type_id"] = "\(questionTypeId)" }
            let res: ApiResponse<PrivateWrongListData> = try await client.get("questions/private-wrong", query: query)
            local.upsertPrivateFromRemote(try res.unwrap().private_wrongs)
        } catch { }
    }
}

struct CollectToPrivateBody: Encodable {
    let question_id: Int
    let personal_note: String?
}
