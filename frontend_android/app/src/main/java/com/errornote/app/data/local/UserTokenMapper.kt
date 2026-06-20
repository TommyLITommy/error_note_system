package com.errornote.app.data.local

import com.errornote.app.data.UserConstants
import com.errornote.app.data.model.CurrentUser

/** Token 与本地用户 ID 映射，与后端 seed_users.py 保持一致 */
object UserTokenMapper {

    fun userIdFromToken(token: String): Int {
        if (token == UserConstants.ADMIN_TOKEN) return 1
        val match = Regex("guest-(\\d+)").find(token)
        return match?.groupValues?.get(1)?.toInt()?.plus(1) ?: 2
    }

    fun currentUserFromToken(token: String): CurrentUser {
        val id = userIdFromToken(token)
        return if (id == 1) {
            CurrentUser(1, "admin", "admin")
        } else {
            CurrentUser(id, "guest${id - 1}", "guest")
        }
    }
}
