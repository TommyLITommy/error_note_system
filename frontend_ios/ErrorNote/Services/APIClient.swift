import Foundation

/// 业务层 API 异常
struct ApiError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/**
 * HTTP 网络客户端
 * 对应 Web 端 utils/request.ts 中的 axios 实例
 * - 自动附加 Authorization 头
 * - 统一 JSON 解码与错误处理
 */
final class APIClient {
    static let shared = APIClient()

    /// 内存中的当前 Token，切换用户时更新
    var authToken: String = UserConstants.defaultToken

    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 120
        session = URLSession(configuration: config)
        decoder = JSONDecoder()
        encoder = JSONEncoder()
    }

    /// 从 UserDefaults 恢复 Token
    func loadSavedToken() {
        authToken = UserDefaults.standard.string(forKey: UserConstants.authTokenKey) ?? UserConstants.defaultToken
    }

    /// 保存并应用新 Token
    func saveToken(_ token: String) {
        authToken = token
        UserDefaults.standard.set(token, forKey: UserConstants.authTokenKey)
    }

    // MARK: - 通用请求

    /// GET 请求并解码 ApiResponse
    func get<T: Decodable>(_ path: String, query: [String: String]? = nil) async throws -> T {
        var components = URLComponents(string: AppConstants.apiBaseURL + path)!
        if let query {
            components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        var request = URLRequest(url: components.url!)
        request.httpMethod = "GET"
        addHeaders(&request)
        return try await perform(request)
    }

    /// POST JSON 请求
    func post<T: Decodable, B: Encodable>(_ path: String, body: B) async throws -> T {
        var request = URLRequest(url: URL(string: AppConstants.apiBaseURL + path)!)
        request.httpMethod = "POST"
        request.httpBody = try encoder.encode(body)
        addHeaders(&request)
        return try await perform(request)
    }

    /// PUT JSON 请求
    func put<T: Decodable, B: Encodable>(_ path: String, body: B) async throws -> T {
        var request = URLRequest(url: URL(string: AppConstants.apiBaseURL + path)!)
        request.httpMethod = "PUT"
        request.httpBody = try encoder.encode(body)
        addHeaders(&request)
        return try await perform(request)
    }

    /// POST 无 body
    func postEmpty(_ path: String) async throws -> ApiResponse<EmptyData> {
        var request = URLRequest(url: URL(string: AppConstants.apiBaseURL + path)!)
        request.httpMethod = "POST"
        request.httpBody = "{}".data(using: .utf8)
        addHeaders(&request)
        return try await perform(request)
    }

    /// DELETE 请求
    func delete(_ path: String) async throws -> ApiResponse<EmptyData> {
        var request = URLRequest(url: URL(string: AppConstants.apiBaseURL + path)!)
        request.httpMethod = "DELETE"
        addHeaders(&request)
        return try await perform(request)
    }

    /// POST 下载 PDF 二进制
    func downloadPdf(_ params: ExportPdfParams) async throws -> Data {
        var request = URLRequest(url: URL(string: AppConstants.apiBaseURL + "questions/export/pdf")!)
        request.httpMethod = "POST"
        request.httpBody = try encoder.encode(params)
        addHeaders(&request)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ApiError(message: "无效响应") }

        if http.statusCode == 403 { throw ApiError(message: "无权限或 Token 无效") }
        if http.statusCode == 429 { throw ApiError(message: "请求过于频繁，请稍后再试") }
        guard (200...299).contains(http.statusCode) else {
            throw ApiError(message: parseErrorMessage(from: data))
        }

        // 校验 PDF 魔数
        if data.count >= 4, String(data: data.prefix(4), encoding: .ascii) == "%PDF" {
            return data
        }
        throw ApiError(message: parseErrorMessage(from: data))
    }

    private func addHeaders(_ request: inout URLRequest) {
        request.setValue(authToken, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }

    private func perform<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ApiError(message: "无效响应") }

        if http.statusCode == 403 { throw ApiError(message: "无权限或 Token 无效") }
        if http.statusCode == 429 { throw ApiError(message: "请求过于频繁，请稍后再试") }
        guard (200...299).contains(http.statusCode) else {
            throw ApiError(message: parseErrorMessage(from: data))
        }

        let apiResponse = try decoder.decode(T.self, from: data)
        // 若外层是 ApiResponse，校验 code
        if let wrapper = apiResponse as? (any ApiResponseCheckable) {
            try wrapper.checkSuccess()
        }
        return apiResponse
    }

    private func parseErrorMessage(from data: Data) -> String {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let msg = json["message"] as? String { return msg }
            if let detail = json["detail"] as? String { return detail }
        }
        return String(data: data, encoding: .utf8) ?? "请求失败"
    }
}

struct EmptyData: Decodable {}

/// 协议：允许泛型 ApiResponse 校验 code
protocol ApiResponseCheckable {
    func checkSuccess() throws
}

extension ApiResponse: ApiResponseCheckable where T == EmptyData? {
    func checkSuccess() throws {
        if code != 200 { throw ApiError(message: message) }
    }
}

extension ApiResponse {
    /// 校验业务 code 并返回 data
    func unwrap() throws -> T {
        if code != 200 { throw ApiError(message: message) }
        guard let data else { throw ApiError(message: "数据为空") }
        return data
    }
}
