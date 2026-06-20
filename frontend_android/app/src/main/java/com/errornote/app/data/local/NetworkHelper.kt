package com.errornote.app.data.local

import com.errornote.app.BuildConfig
import com.errornote.app.data.api.ApiClient
import okhttp3.OkHttpClient
import okhttp3.Request
import java.util.concurrent.TimeUnit

/** 检测后台是否可达（短超时，不阻塞 UI 太久） */
object NetworkHelper {

    private val probeClient = OkHttpClient.Builder()
        .connectTimeout(3, TimeUnit.SECONDS)
        .readTimeout(3, TimeUnit.SECONDS)
        .build()

    fun isBackendAvailable(): Boolean {
        return try {
            val request = Request.Builder()
                .url("${BuildConfig.API_BASE_URL}auth/me")
                .addHeader("Authorization", ApiClient.authToken)
                .get()
                .build()
            probeClient.newCall(request).execute().use { it.isSuccessful }
        } catch (_: Exception) {
            false
        }
    }
}
