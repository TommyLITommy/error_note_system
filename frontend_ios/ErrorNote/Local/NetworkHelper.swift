import Foundation

/// 探测后端是否可用（与 Android NetworkHelper 一致）
enum NetworkHelper {
    static func isBackendAvailable() async -> Bool {
        guard let url = URL(string: AppConstants.apiBaseURL + "auth/me") else { return false }
        var request = URLRequest(url: url, timeoutInterval: 3)
        request.httpMethod = "GET"
        request.setValue(APIClient.shared.authToken, forHTTPHeaderField: "Authorization")
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return false }
            return (200...299).contains(http.statusCode)
        } catch {
            return false
        }
    }
}
