package com.errornote.app.data.local

import android.content.Context
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import com.errornote.app.data.UserConstants
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

/**
 * Token 本地持久化，对应 Web 端 localStorage + setAuthToken。
 * 切换用户时写入新 Token，下次启动自动恢复。
 */
class TokenStore(private val context: Context) {

    private val tokenKey = stringPreferencesKey(UserConstants.AUTH_TOKEN_KEY)

    /** 监听 Token 变化（用于 UI 响应式更新） */
    val tokenFlow: Flow<String> = context.errorNotePrefs.data.map { prefs ->
        prefs[tokenKey] ?: UserConstants.DEFAULT_TOKEN
    }

    /** 读取当前 Token（挂起函数） */
    suspend fun getToken(): String {
        return context.errorNotePrefs.data.map { prefs ->
            prefs[tokenKey] ?: UserConstants.DEFAULT_TOKEN
        }.first()
    }

    /** 保存新 Token */
    suspend fun saveToken(token: String) {
        context.errorNotePrefs.edit { prefs ->
            prefs[tokenKey] = token
        }
    }
}
