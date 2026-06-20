package com.errornote.app.data.api

import com.errornote.app.BuildConfig
import okhttp3.Interceptor
import okhttp3.OkHttpClient
import okhttp3.logging.HttpLoggingInterceptor
import retrofit2.Retrofit
import retrofit2.converter.gson.GsonConverterFactory
import java.util.concurrent.TimeUnit

/**
 * 网络客户端工厂，对应 Web 端 utils/request.ts 中的 axios 实例。
 * - 自动附加 Authorization 请求头
 * - 统一超时与日志
 */
object ApiClient {

    /** 内存中的当前 Token，由 AuthRepository 同步更新 */
    @Volatile
    var authToken: String = com.errornote.app.data.UserConstants.DEFAULT_TOKEN

    /** 请求拦截器：为每个请求注入 Token */
    private val authInterceptor = Interceptor { chain ->
        val request = chain.request().newBuilder()
            .addHeader("Authorization", authToken)
            .addHeader("Content-Type", "application/json")
            .build()
        chain.proceed(request)
    }

    private val logging = HttpLoggingInterceptor().apply {
        level = HttpLoggingInterceptor.Level.BODY
    }

    private val okHttpClient = OkHttpClient.Builder()
        .addInterceptor(authInterceptor)
        .addInterceptor(logging)
        .connectTimeout(30, TimeUnit.SECONDS)
        .readTimeout(120, TimeUnit.SECONDS) // PDF 导出可能较慢
        .build()

    private val retrofit = Retrofit.Builder()
        .baseUrl(BuildConfig.API_BASE_URL)
        .client(okHttpClient)
        .addConverterFactory(GsonConverterFactory.create())
        .build()

    val api: ErrorNoteApi = retrofit.create(ErrorNoteApi::class.java)
}
