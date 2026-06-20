package com.errornote.app.data

/**
 * 用户账号常量，与 Web 端 constants/users.ts 保持一致。
 * 系统无需传统登录，通过切换 Token 模拟不同用户身份。
 */
object UserConstants {
    /** DataStore 中保存 Token 的键名 */
    const val AUTH_TOKEN_KEY = "error_note_auth_token"

    /** 管理员 Token */
    const val ADMIN_TOKEN = "Bearer error-note-admin-token"

    /** 默认 Token（首次启动使用管理员） */
    const val DEFAULT_TOKEN = ADMIN_TOKEN

    /** 可选账号列表：1 管理员 + 10 访客 */
    data class UserAccount(val label: String, val token: String, val role: String)

    val USER_ACCOUNTS: List<UserAccount> = buildList {
        add(UserAccount("管理员 admin", ADMIN_TOKEN, "admin"))
        for (i in 1..10) {
            add(
                UserAccount(
                    label = "访客 guest$i",
                    token = "Bearer error-note-guest-${i.toString().padStart(2, '0')}",
                    role = "guest"
                )
            )
        }
    }
}

/**
 * 难度选项，与 Web 端 constants/difficulty.ts 一致。
 */
object DifficultyConstants {
    val LABELS = listOf("", "简单", "较易", "中等", "较难", "困难")

    val OPTIONS = listOf(
        1 to "1 - 简单",
        2 to "2 - 较易",
        3 to "3 - 中等",
        4 to "4 - 较难",
        5 to "5 - 困难"
    )
}

/** 分页大小，与 WrongQuestionBank.tsx 中 pageSize 一致 */
const val PAGE_SIZE = 10

/** 复习模式单次加载上限，与 ReviewSession.tsx 中 REVIEW_LIMIT 一致 */
const val REVIEW_LIMIT = 500

/** 导出 PDF 时「混合题型」哨兵值 */
const val MIXED_QUESTION_TYPE = 0
