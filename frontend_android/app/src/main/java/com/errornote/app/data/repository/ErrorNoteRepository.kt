package com.errornote.app.data.repository

import android.content.Context
import com.errornote.app.data.api.ApiClient
import com.errornote.app.data.local.*
import com.errornote.app.data.local.entity.*
import com.errornote.app.data.model.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext
import java.io.File

/**
 * 数据仓库：在线优先同步后台，离线回退本地 Room 数据库。
 * 所有读写先保证本地可用，联网时额外与后台同步。
 */
class ErrorNoteRepository private constructor(context: Context) {

    private val appContext = context.applicationContext
    private val api = ApiClient.api
    private val tokenStore = TokenStore(appContext)
    private val dao = ErrorNoteDatabase.getInstance(appContext).errorNoteDao()
    private val local = LocalDataSource(dao)

    companion object {
        @Volatile
        private var instance: ErrorNoteRepository? = null

        fun getInstance(context: Context): ErrorNoteRepository {
            return instance ?: synchronized(this) {
                instance ?: ErrorNoteRepository(context.applicationContext).also { instance = it }
            }
        }
    }

    suspend fun initToken() {
        val token = tokenStore.tokenFlow.first()
        ApiClient.authToken = token
    }

    suspend fun switchToken(token: String) {
        tokenStore.saveToken(token)
        ApiClient.authToken = token
    }

    suspend fun getCurrentToken(): String = tokenStore.tokenFlow.first()

    private suspend fun currentUserId(): Int =
        UserTokenMapper.userIdFromToken(getCurrentToken())

    /** 获取当前用户信息 */
    suspend fun getMe(): Result<CurrentUser> = withContext(Dispatchers.IO) {
        val token = getCurrentToken()
        if (NetworkHelper.isBackendAvailable()) {
            try {
                val res = api.getMe()
                ensureSuccess(res)
                return@withContext Result.success(res.data!!.user)
            } catch (_: Exception) { /* fall through to local */ }
        }
        Result.success(UserTokenMapper.currentUserFromToken(token))
    }

    suspend fun getSubjects(): Result<List<Subject>> = withContext(Dispatchers.IO) {
        syncSubjectsFromRemoteIfAvailable()
        Result.success(local.getSubjects())
    }

    suspend fun getQuestionTypes(subjectId: Int): Result<List<QuestionType>> = withContext(Dispatchers.IO) {
        syncQuestionTypesFromRemoteIfAvailable(subjectId)
        Result.success(local.getQuestionTypesWithLocalCounts(subjectId, currentUserId()))
    }

    suspend fun createQuestionType(subjectId: Int, name: String, description: String? = null): Result<QuestionType> =
        withContext(Dispatchers.IO) {
            try {
                if (!NetworkHelper.isBackendAvailable()) {
                    return@withContext Result.failure(Exception("管理题型需要联网"))
                }
                val res = api.createQuestionType(subjectId, QuestionTypeCreateBody(name, description))
                ensureSuccess(res)
                syncQuestionTypesFromRemoteIfAvailable(subjectId)
                val qt = res.data!!.question_type
                Result.success(qt)
            } catch (e: ApiException) {
                Result.failure(e)
            } catch (e: Exception) {
                Result.failure(Exception(e.message ?: "创建题型失败"))
            }
        }

    suspend fun updateQuestionType(typeId: Int, subjectId: Int, name: String): Result<Unit> =
        withContext(Dispatchers.IO) {
            try {
                if (!NetworkHelper.isBackendAvailable()) {
                    return@withContext Result.failure(Exception("管理题型需要联网"))
                }
                val res = api.updateQuestionType(typeId, QuestionTypeUpdateBody(name = name))
                ensureSuccess(res)
                syncQuestionTypesFromRemoteIfAvailable(subjectId)
                Result.success(Unit)
            } catch (e: ApiException) {
                Result.failure(e)
            } catch (e: Exception) {
                Result.failure(Exception(e.message ?: "更新题型失败"))
            }
        }

    suspend fun deleteQuestionType(typeId: Int, subjectId: Int): Result<Unit> =
        withContext(Dispatchers.IO) {
            try {
                if (!NetworkHelper.isBackendAvailable()) {
                    return@withContext Result.failure(Exception("管理题型需要联网"))
                }
                val res = api.deleteQuestionType(typeId)
                ensureSuccess(res)
                syncQuestionTypesFromRemoteIfAvailable(subjectId)
                Result.success(Unit)
            } catch (e: ApiException) {
                Result.failure(e)
            } catch (e: Exception) {
                Result.failure(Exception(e.message ?: "删除题型失败"))
            }
        }

    suspend fun getPublicWrongList(
        subjectId: Int? = null,
        questionTypeId: Int? = null,
        skip: Int = 0,
        limit: Int = 10
    ): Result<Pair<List<PublicWrongBank>, Int>> = withContext(Dispatchers.IO) {
        syncPublicWrongsFromRemoteIfAvailable(subjectId, questionTypeId, skip, limit)
        Result.success(local.getPublicWrongList(subjectId, questionTypeId, skip, limit))
    }

    suspend fun getPrivateWrongList(
        subjectId: Int? = null,
        questionTypeId: Int? = null,
        skip: Int = 0,
        limit: Int = 10
    ): Result<Pair<List<UserPrivateWrong>, Int>> = withContext(Dispatchers.IO) {
        syncPrivateWrongsFromRemoteIfAvailable(subjectId, questionTypeId, skip, limit)
        Result.success(local.getPrivateWrongList(currentUserId(), subjectId, questionTypeId, skip, limit))
    }

    suspend fun contributeToPublic(questionId: Int): Result<Unit> = withContext(Dispatchers.IO) {
        try {
            local.contributeToPublic(questionId, currentUserId())
            if (NetworkHelper.isBackendAvailable()) {
                runCatching {
                    val res = api.contributeToPublic(QuestionIdBody(questionId))
                    ensureSuccess(res)
                }
            }
            Result.success(Unit)
        } catch (e: ApiException) {
            Result.failure(e)
        } catch (e: Exception) {
            Result.failure(Exception(e.message ?: "操作失败"))
        }
    }

    suspend fun collectToPrivate(questionId: Int, note: String? = null): Result<Unit> = withContext(Dispatchers.IO) {
        try {
            local.collectToPrivate(questionId, currentUserId(), note)
            if (NetworkHelper.isBackendAvailable()) {
                runCatching {
                    val res = api.collectToPrivate(CollectToPrivateBody(questionId, note))
                    ensureSuccess(res)
                }
            }
            Result.success(Unit)
        } catch (e: ApiException) {
            Result.failure(e)
        } catch (e: Exception) {
            Result.failure(Exception(e.message ?: "操作失败"))
        }
    }

    suspend fun deletePrivateWrong(wrongId: Int): Result<Unit> = withContext(Dispatchers.IO) {
        try {
            local.deletePrivateWrong(wrongId)
            if (NetworkHelper.isBackendAvailable()) {
                runCatching {
                    val res = api.deletePrivateWrong(wrongId)
                    ensureSuccess(res)
                }
            }
            Result.success(Unit)
        } catch (e: Exception) {
            Result.failure(Exception(e.message ?: "删除失败"))
        }
    }

    suspend fun deletePublicWrong(wrongId: Int): Result<Unit> = withContext(Dispatchers.IO) {
        try {
            local.deletePublicWrong(wrongId)
            if (NetworkHelper.isBackendAvailable()) {
                runCatching {
                    val res = api.deletePublicWrong(wrongId)
                    ensureSuccess(res)
                }
            }
            Result.success(Unit)
        } catch (e: Exception) {
            Result.failure(Exception(e.message ?: "删除失败"))
        }
    }

    suspend fun addPrivateWrong(body: AddPrivateWrongBody): Result<Unit> = withContext(Dispatchers.IO) {
        try {
            local.addPrivateWrong(body, currentUserId())
            if (NetworkHelper.isBackendAvailable()) {
                runCatching {
                    val res = api.addPrivateWrong(body)
                    ensureSuccess(res)
                }
            }
            Result.success(Unit)
        } catch (e: Exception) {
            Result.failure(Exception(e.message ?: "添加失败"))
        }
    }

    suspend fun batchAddPrivateWrong(body: BatchAddPrivateWrongBody): Result<String> = withContext(Dispatchers.IO) {
        try {
            val count = local.batchAddPrivateWrong(body, currentUserId())
            if (NetworkHelper.isBackendAvailable()) {
                runCatching {
                    val res = api.batchAddPrivateWrong(body)
                    ensureSuccess(res)
                }
            }
            Result.success("成功导入 $count 题")
        } catch (e: Exception) {
            Result.failure(Exception(e.message ?: "批量导入失败"))
        }
    }

    suspend fun exportPdf(params: ExportPdfParams, cacheDir: File, isAdmin: Boolean): Result<File> =
        withContext(Dispatchers.IO) {
            try {
                if (NetworkHelper.isBackendAvailable()) {
                    try {
                        val responseBody = api.exportPdf(params)
                        val bytes = responseBody.bytes()
                        if (bytes.size >= 4 && bytes.copyOf(4).contentEquals("%PDF".toByteArray())) {
                            val file = File(cacheDir, "错题导出_${System.currentTimeMillis()}.pdf")
                            file.writeBytes(bytes)
                            return@withContext Result.success(file)
                        }
                    } catch (_: Exception) { /* fallback to local */ }
                }

                val subjectName = local.getSubjects().find { it.id == params.subject_id }?.name ?: "错题"
                val items = local.collectExportItems(currentUserId(), isAdmin, params)
                if (items.isEmpty()) return@withContext Result.failure(Exception("没有可导出的错题"))
                val file = File(cacheDir, "错题导出_${System.currentTimeMillis()}.pdf")
                LocalPdfExporter.export(subjectName, items, file)
                Result.success(file)
            } catch (e: Exception) {
                Result.failure(Exception(e.message ?: "导出失败"))
            }
        }

    private suspend fun syncSubjectsFromRemoteIfAvailable() {
        if (!NetworkHelper.isBackendAvailable()) return
        try {
            val res = api.getSubjects()
            ensureSuccess(res)
            val subjects = res.data!!.subjects
            if (subjects.isNotEmpty()) local.replaceSubjects(subjects)
        } catch (_: Exception) { }
    }

    private suspend fun syncQuestionTypesFromRemoteIfAvailable(subjectId: Int) {
        if (!NetworkHelper.isBackendAvailable()) return
        try {
            val res = api.getSubjectQuestionTypes(subjectId)
            ensureSuccess(res)
            val types = res.data!!.question_types
            if (types.isNotEmpty()) local.replaceQuestionTypes(subjectId, types)
        } catch (_: Exception) { }
    }

    private suspend fun syncPublicWrongsFromRemoteIfAvailable(
        subjectId: Int?, questionTypeId: Int?, skip: Int, limit: Int
    ) {
        if (!NetworkHelper.isBackendAvailable()) return
        try {
            val res = api.getPublicWrongList(subjectId, questionTypeId, skip, limit)
            ensureSuccess(res)
            local.replacePublicWrongs(res.data!!.public_wrongs, subjectId, questionTypeId)
        } catch (_: Exception) { }
    }

    private suspend fun syncPrivateWrongsFromRemoteIfAvailable(
        subjectId: Int?, questionTypeId: Int?, skip: Int, limit: Int
    ) {
        if (!NetworkHelper.isBackendAvailable()) return
        try {
            val res = api.getPrivateWrongList(subjectId, questionTypeId, skip, limit)
            ensureSuccess(res)
            local.upsertPrivateWrongsFromRemote(res.data!!.private_wrongs)
        } catch (_: Exception) { }
    }

    private fun <T> ensureSuccess(res: ApiResponse<T>) {
        if (res.code != 200) throw ApiException(res.message)
    }
}

/** 业务层异常，code != 200 时抛出 */
class ApiException(message: String) : Exception(message)
