package com.errornote.app.data.local

import com.errornote.app.data.model.*
import com.errornote.app.data.repository.ApiException
import com.errornote.app.data.local.entity.*
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.random.Random

/**
 * Room 本地数据读写，供离线模式与在线缓存共用。
 */
class LocalDataSource(private val dao: ErrorNoteDao) {

    suspend fun getSubjects(): List<Subject> =
        dao.getAllSubjects().map { it.toModel() }

    suspend fun replaceSubjects(subjects: List<Subject>) {
        dao.clearSubjects()
        dao.insertSubjects(subjects.map { it.toEntity() })
    }

    suspend fun replaceQuestionTypes(subjectId: Int, types: List<QuestionType>) {
        dao.clearQuestionTypesForSubject(subjectId)
        dao.insertQuestionTypes(types.map { it.toEntity() })
    }

    suspend fun getQuestionTypesWithLocalCounts(subjectId: Int, userId: Int): List<QuestionType> {
        return dao.getQuestionTypesBySubject(subjectId).map { type ->
            val publicCount = dao.countPublicWrongs(subjectId, type.id)
            val privateCount = dao.countPrivateWrongs(userId, subjectId, type.id)
            type.copy(question_count = publicCount + privateCount).toModel()
        }
    }

    suspend fun getPublicWrongList(
        subjectId: Int?,
        questionTypeId: Int?,
        skip: Int,
        limit: Int
    ): Pair<List<PublicWrongBank>, Int> {
        val total = dao.countPublicWrongs(subjectId, questionTypeId)
        val list = dao.queryPublicWrongs(subjectId, questionTypeId, skip, limit).map { it.toModel() }
        return list to total
    }

    suspend fun replacePublicWrongs(wrongs: List<PublicWrongBank>, subjectId: Int?, typeId: Int?) {
        // 仅替换当前筛选范围内的远程数据：简化处理为 upsert
        dao.insertPublicWrongs(wrongs.map { w ->
            PublicWrongEntity(
                w.id, w.question_id, w.total_wrong_count, w.total_collect_count,
                w.title, w.answer, w.analysis, w.difficulty,
                subjectId ?: inferSubjectId(w.subject_name),
                w.subject_name,
                typeId ?: 0,
                w.question_type_name, w.created_at
            )
        })
    }

    suspend fun upsertPublicWrongsFromRemote(wrongs: List<PublicWrongBank>) {
        dao.insertPublicWrongs(wrongs.map { w ->
            PublicWrongEntity(
                w.id, w.question_id, w.total_wrong_count, w.total_collect_count,
                w.title, w.answer, w.analysis, w.difficulty,
                inferSubjectId(w.subject_name), w.subject_name,
                inferTypeId(w.question_type_name), w.question_type_name, w.created_at
            )
        })
    }

    suspend fun getPrivateWrongList(
        userId: Int,
        subjectId: Int?,
        questionTypeId: Int?,
        skip: Int,
        limit: Int
    ): Pair<List<UserPrivateWrong>, Int> {
        val total = dao.countPrivateWrongs(userId, subjectId, questionTypeId)
        val list = dao.queryPrivateWrongs(userId, subjectId, questionTypeId, skip, limit).map { it.toModel() }
        return list to total
    }

    suspend fun upsertPrivateWrongsFromRemote(wrongs: List<UserPrivateWrong>) {
        dao.insertPrivateWrongs(wrongs.map { w ->
            PrivateWrongEntity(
                w.id, w.user_id, w.question_id, w.wrong_count, w.source, w.personal_note,
                w.title, w.answer, w.analysis, w.difficulty,
                inferSubjectId(w.subject_name), w.subject_name,
                inferTypeId(w.question_type_name), w.question_type_name, w.created_at
            )
        })
    }

    suspend fun addPrivateWrong(body: AddPrivateWrongBody, userId: Int): UserPrivateWrong {
        val subject = dao.getAllSubjects().find { it.id == body.subject_id }
        val types = dao.getQuestionTypesBySubject(body.subject_id)
        val type = types.find { it.id == body.question_type_id }
        val questionId = nextQuestionId()
        val wrongId = dao.maxPrivateWrongId() + 1
        val entity = PrivateWrongEntity(
            id = wrongId,
            user_id = userId,
            question_id = questionId,
            wrong_count = 1,
            source = "import",
            personal_note = body.personal_note,
            title = body.title,
            answer = body.answer,
            analysis = body.analysis,
            difficulty = body.difficulty,
            subject_id = body.subject_id,
            subject_name = subject?.name,
            question_type_id = body.question_type_id,
            question_type_name = type?.name,
            created_at = nowIso()
        )
        dao.insertPrivateWrong(entity)
        return entity.toModel()
    }

    suspend fun batchAddPrivateWrong(body: BatchAddPrivateWrongBody, userId: Int): Int {
        var count = 0
        body.items.forEach { item ->
            addPrivateWrong(
                AddPrivateWrongBody(
                    body.subject_id, body.question_type_id,
                    item.title, item.answer, item.analysis, body.difficulty, item.personal_note
                ),
                userId
            )
            count++
        }
        return count
    }

    suspend fun deletePrivateWrong(wrongId: Int) {
        dao.deletePrivateWrong(wrongId)
    }

    suspend fun deletePublicWrong(wrongId: Int) {
        dao.deletePublicWrong(wrongId)
    }

    suspend fun contributeToPublic(questionId: Int, userId: Int) {
        val private = dao.getPrivateWrongByQuestionId(userId, questionId)
            ?: throw ApiException("未找到对应个人错题")
        val existing = dao.getPublicWrongByQuestionId(questionId)
        if (existing != null) {
            dao.insertPublicWrong(
                existing.copy(
                    total_wrong_count = existing.total_wrong_count + 1
                )
            )
        } else {
            val id = dao.maxPublicWrongId() + 1
            dao.insertPublicWrong(
                PublicWrongEntity(
                    id = id,
                    question_id = questionId,
                    total_wrong_count = private.wrong_count,
                    total_collect_count = 0,
                    title = private.title,
                    answer = private.answer,
                    analysis = private.analysis,
                    difficulty = private.difficulty,
                    subject_id = private.subject_id,
                    subject_name = private.subject_name,
                    question_type_id = private.question_type_id,
                    question_type_name = private.question_type_name,
                    created_at = nowIso()
                )
            )
        }
    }

    suspend fun collectToPrivate(questionId: Int, userId: Int, note: String?) {
        if (dao.getPrivateWrongByQuestionId(userId, questionId) != null) {
            throw ApiException("该题已在个人错题库中")
        }
        val public = dao.getPublicWrongByQuestionId(questionId)
            ?: throw ApiException("未找到对应公共错题")
        val id = dao.maxPrivateWrongId() + 1
        dao.insertPrivateWrong(
            PrivateWrongEntity(
                id = id,
                user_id = userId,
                question_id = questionId,
                wrong_count = 1,
                source = "collect",
                personal_note = note,
                title = public.title,
                answer = public.answer,
                analysis = public.analysis,
                difficulty = public.difficulty,
                subject_id = public.subject_id,
                subject_name = public.subject_name,
                question_type_id = public.question_type_id,
                question_type_name = public.question_type_name,
                created_at = nowIso()
            )
        )
        dao.insertPublicWrong(
            public.copy(total_collect_count = public.total_collect_count + 1)
        )
    }

    suspend fun collectExportItems(
        userId: Int,
        isAdmin: Boolean,
        params: ExportPdfParams
    ): List<ExportItem> {
        val typeId = params.question_type_id
        val limit = 500
        val privateItems = if (!isAdmin && params.source in listOf("private", "mixed")) {
            dao.queryPrivateWrongsForExport(userId, params.subject_id, typeId, limit)
        } else emptyList()
        val publicItems = if (params.source in listOf("public", "mixed") || isAdmin) {
            dao.queryPublicWrongsForExport(params.subject_id, typeId, limit)
        } else emptyList()

        val byQuestionId = linkedMapOf<Int, ExportItem>()
        privateItems.forEach { w ->
            byQuestionId[w.question_id] = ExportItem(
                w.title, w.answer, w.analysis, w.subject_name, w.question_type_name, w.difficulty
            )
        }
        publicItems.forEach { w ->
            if (!byQuestionId.containsKey(w.question_id)) {
                byQuestionId[w.question_id] = ExportItem(
                    w.title, w.answer, w.analysis, w.subject_name, w.question_type_name, w.difficulty
                )
            }
        }
        var items = byQuestionId.values.toList()
        if (params.shuffle) items = items.shuffled(Random(System.currentTimeMillis()))
        return items.take(params.count.coerceIn(1, 50))
    }

    private suspend fun nextQuestionId(): Int {
        return maxOf(dao.maxQuestionIdFromPublic(), dao.maxQuestionIdFromPrivate()) + 1
    }

    private fun inferSubjectId(name: String?): Int = when (name) {
        "数学" -> 1
        "物理" -> 2
        "化学" -> 3
        else -> 1
    }

    private fun inferTypeId(name: String?): Int = 1

    private fun nowIso(): String =
        SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).format(Date())
}

data class ExportItem(
    val title: String,
    val answer: String?,
    val analysis: String?,
    val subjectName: String?,
    val typeName: String?,
    val difficulty: Int
)
