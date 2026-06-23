import Foundation

/// Token 与本地用户 ID 映射，与 Android / 后端 seed_users 一致
enum UserTokenMapper {
    static func userId(from token: String) -> Int {
        if token == UserConstants.adminToken { return 1 }
        if let regex = try? NSRegularExpression(pattern: "guest-(\\d+)"),
           let match = regex.firstMatch(in: token, range: NSRange(token.startIndex..., in: token)),
           let range = Range(match.range(at: 1), in: token),
           let n = Int(token[range]) {
            return n + 1
        }
        return 2
    }

    static func currentUser(from token: String) -> CurrentUser {
        let id = userId(from: token)
        if id == 1 {
            return CurrentUser(id: 1, username: "admin", role: "admin")
        }
        return CurrentUser(id: id, username: "guest\(id - 1)", role: "guest")
    }
}
