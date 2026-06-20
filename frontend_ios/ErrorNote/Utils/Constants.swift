import Foundation

/// 应用常量，对应 Web 端 constants/ 目录
enum AppConstants {
    /// 分页大小，与 WrongQuestionBank.tsx 一致
    static let pageSize = 10
    /// 复习单次加载上限
    static let reviewLimit = 500
    /// 混合题型哨兵值
    static let mixedQuestionType = 0

    /**
     * API 基地址
     * - 模拟器：localhost 可直接访问宿主机
     * - 真机：改为电脑局域网 IP，如 http://192.168.1.100:8000/api/
     */
    static let apiBaseURL = "http://127.0.0.1:8000/api/"
}

/// 用户 Token 常量，与 Web 端 constants/users.ts 一致
enum UserConstants {
    static let authTokenKey = "error_note_auth_token"
    static let adminToken = "Bearer error-note-admin-token"
    static let defaultToken = adminToken

    struct UserAccount: Identifiable {
        let id = UUID()
        let label: String
        let token: String
        let role: String
    }

    /// 1 管理员 + 10 访客
    static let userAccounts: [UserAccount] = {
        var list = [UserAccount(label: "管理员 admin", token: adminToken, role: "admin")]
        for i in 1...10 {
            list.append(UserAccount(
                label: "访客 guest\(i)",
                token: "Bearer error-note-guest-\(String(format: "%02d", i))",
                role: "guest"
            ))
        }
        return list
    }()
}

/// 难度标签，与 constants/difficulty.ts 一致
enum DifficultyConstants {
    static let labels = ["", "简单", "较易", "中等", "较难", "困难"]
    static let options: [(Int, String)] = [
        (1, "1 - 简单"), (2, "2 - 较易"), (3, "3 - 中等"), (4, "4 - 较难"), (5, "5 - 困难")
    ]
}
