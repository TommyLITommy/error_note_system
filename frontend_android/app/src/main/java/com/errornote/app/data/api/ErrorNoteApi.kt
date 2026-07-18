package com.errornote.app.data.api

import com.errornote.app.data.model.*
import okhttp3.ResponseBody
import retrofit2.http.*

/**
 * Retrofit API 接口定义，与 Web 端 api/questions.ts、api/auth.ts、api/export.ts 一一对应。
 * 所有路径相对于 BuildConfig.API_BASE_URL（/api/）。
 */
interface ErrorNoteApi {

    // ---------- 认证 ----------
    @GET("auth/me")
    suspend fun getMe(): ApiResponse<UserData>

    // ---------- 科目与题型 ----------
    @GET("questions/subjects")
    suspend fun getSubjects(): ApiResponse<SubjectsData>

    @GET("questions/subjects/{subjectId}/types")
    suspend fun getSubjectQuestionTypes(@Path("subjectId") subjectId: Int): ApiResponse<QuestionTypesData>

    @POST("questions/subjects/{subjectId}/types")
    suspend fun createQuestionType(
        @Path("subjectId") subjectId: Int,
        @Body body: QuestionTypeCreateBody
    ): ApiResponse<QuestionTypeData>

    @PUT("questions/question-types/{typeId}")
    suspend fun updateQuestionType(
        @Path("typeId") typeId: Int,
        @Body body: QuestionTypeUpdateBody
    ): ApiResponse<QuestionTypeData>

    @DELETE("questions/question-types/{typeId}")
    suspend fun deleteQuestionType(@Path("typeId") typeId: Int): ApiResponse<Any?>

    @GET("questions/question-types/{typeId}/count")
    suspend fun getQuestionTypeCount(@Path("typeId") typeId: Int): ApiResponse<Map<String, Int>>

    // ---------- 公共错题库 ----------
    @GET("questions/public-wrong")
    suspend fun getPublicWrongList(
        @Query("subject_id") subjectId: Int? = null,
        @Query("question_type_id") questionTypeId: Int? = null,
        @Query("skip") skip: Int? = null,
        @Query("limit") limit: Int? = null
    ): ApiResponse<PublicWrongListData>

    @POST("questions/contribute-to-public")
    suspend fun contributeToPublic(@Body body: QuestionIdBody): ApiResponse<Any?>

    @DELETE("questions/public-wrong/{wrongId}")
    suspend fun deletePublicWrong(@Path("wrongId") wrongId: Int): ApiResponse<Any?>

    // ---------- 个人私有错题 ----------
    @GET("questions/private-wrong")
    suspend fun getPrivateWrongList(
        @Query("subject_id") subjectId: Int? = null,
        @Query("question_type_id") questionTypeId: Int? = null,
        @Query("skip") skip: Int? = null,
        @Query("limit") limit: Int? = null
    ): ApiResponse<PrivateWrongListData>

    @POST("questions/collect-to-private")
    suspend fun collectToPrivate(@Body body: CollectToPrivateBody): ApiResponse<Any?>

    @POST("questions/add-private-wrong")
    suspend fun addPrivateWrong(@Body body: AddPrivateWrongBody): ApiResponse<Any?>

    @POST("questions/batch-add-private-wrong")
    suspend fun batchAddPrivateWrong(@Body body: BatchAddPrivateWrongBody): ApiResponse<BatchAddResultData>

    @DELETE("questions/private-wrong/{wrongId}")
    suspend fun deletePrivateWrong(@Path("wrongId") wrongId: Int): ApiResponse<Any?>

    // ---------- PDF 导出（返回二进制流） ----------
    @POST("questions/export/pdf")
    @Streaming
    suspend fun exportPdf(@Body params: ExportPdfParams): ResponseBody
}
