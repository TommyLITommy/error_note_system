import Foundation

/**
 * 数据仓库层
 * 对应 Web 端 api/*.ts + AuthContext 的数据访问职责
 * 封装所有 REST 接口调用
 */
final class ErrorNoteRepository {
    static let shared = ErrorNoteRepository()
    private let client = APIClient.shared
    private init() {}

    // MARK: - 认证

    func getMe() async throws -> CurrentUser {
        let res: ApiResponse<UserData> = try await client.get("auth/me")
        return try res.unwrap().user
    }

    // MARK: - 科目与题型

    func getSubjects() async throws -> [Subject] {
        let res: ApiResponse<SubjectsData> = try await client.get("questions/subjects")
        return try res.unwrap().subjects
    }

    func getQuestionTypes(subjectId: Int) async throws -> [QuestionType] {
        let res: ApiResponse<QuestionTypesData> = try await client.get("questions/subjects/\(subjectId)/types")
        return try res.unwrap().question_types
    }

    // MARK: - 公共错题

    func getPublicWrongList(subjectId: Int?, questionTypeId: Int?, skip: Int, limit: Int) async throws -> (list: [PublicWrongBank], total: Int) {
        var query: [String: String] = ["skip": "\(skip)", "limit": "\(limit)"]
        if let subjectId { query["subject_id"] = "\(subjectId)" }
        if let questionTypeId, questionTypeId > 0 { query["question_type_id"] = "\(questionTypeId)" }
        let res: ApiResponse<PublicWrongListData> = try await client.get("questions/public-wrong", query: query)
        let data = try res.unwrap()
        return (data.public_wrongs, data.total ?? data.public_wrongs.count)
    }

    func contributeToPublic(questionId: Int) async throws {
        let res: ApiResponse<EmptyData?> = try await client.post("questions/contribute-to-public", body: QuestionIdBody(question_id: questionId))
        if res.code != 200 { throw ApiError(message: res.message) }
    }

    func deletePublicWrong(wrongId: Int) async throws {
        let res: ApiResponse<EmptyData> = try await client.delete("questions/public-wrong/\(wrongId)")
        if res.code != 200 { throw ApiError(message: res.message) }
    }

    // MARK: - 个人错题

    func getPrivateWrongList(subjectId: Int?, questionTypeId: Int?, skip: Int, limit: Int) async throws -> (list: [UserPrivateWrong], total: Int) {
        var query: [String: String] = ["skip": "\(skip)", "limit": "\(limit)"]
        if let subjectId { query["subject_id"] = "\(subjectId)" }
        if let questionTypeId, questionTypeId > 0 { query["question_type_id"] = "\(questionTypeId)" }
        let res: ApiResponse<PrivateWrongListData> = try await client.get("questions/private-wrong", query: query)
        let data = try res.unwrap()
        return (data.private_wrongs, data.total ?? data.private_wrongs.count)
    }

    func collectToPrivate(questionId: Int) async throws {
        let res: ApiResponse<EmptyData?> = try await client.post("questions/collect-to-private", body: QuestionIdBody(question_id: questionId))
        if res.code != 200 { throw ApiError(message: res.message) }
    }

    func deletePrivateWrong(wrongId: Int) async throws {
        let res: ApiResponse<EmptyData> = try await client.delete("questions/private-wrong/\(wrongId)")
        if res.code != 200 { throw ApiError(message: res.message) }
    }

    func addPrivateWrong(_ body: AddPrivateWrongBody) async throws {
        let res: ApiResponse<EmptyData?> = try await client.post("questions/add-private-wrong", body: body)
        if res.code != 200 { throw ApiError(message: res.message) }
    }

    func batchAddPrivateWrong(_ body: BatchAddPrivateWrongBody) async throws -> String {
        let res: ApiResponse<[String: Int]?> = try await client.post("questions/batch-add-private-wrong", body: body)
        if res.code != 200 { throw ApiError(message: res.message) }
        return res.message
    }

    // MARK: - PDF 导出

    func exportPdf(_ params: ExportPdfParams) async throws -> Data {
        try await client.downloadPdf(params)
    }
}
