package com.errornote.app.data.local.entity

import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey
import com.errornote.app.data.model.*

@Entity(tableName = "subjects")
data class SubjectEntity(
    @PrimaryKey val id: Int,
    val name: String,
    val icon: String?,
    val sort_order: Int,
    val created_at: String?
) {
    fun toModel() = Subject(id, name, icon, sort_order, created_at)
}

fun Subject.toEntity() = SubjectEntity(id, name, icon, sort_order, created_at)

@Entity(
    tableName = "question_types",
    indices = [Index("subject_id")]
)
data class QuestionTypeEntity(
    @PrimaryKey val id: Int,
    val subject_id: Int,
    val name: String,
    val description: String?,
    val sort_order: Int,
    val created_at: String?,
    val question_count: Int = 0,
    val user_id: Int? = null,
) {
    fun toModel() = QuestionType(
        id, subject_id, name, description, sort_order, created_at, question_count,
        user_id, is_custom = user_id != null
    )
}

fun QuestionType.toEntity() = QuestionTypeEntity(
    id, subject_id, name, description, sort_order, created_at, question_count ?: 0, user_id
)

@Entity(
    tableName = "public_wrongs",
    indices = [Index("subject_id"), Index("question_type_id"), Index("question_id")]
)
data class PublicWrongEntity(
    @PrimaryKey val id: Int,
    val question_id: Int,
    val total_wrong_count: Int,
    val total_collect_count: Int,
    val title: String,
    val answer: String?,
    val analysis: String?,
    val difficulty: Int,
    val subject_id: Int,
    val subject_name: String?,
    val question_type_id: Int,
    val question_type_name: String?,
    val created_at: String?
) {
    fun toModel() = PublicWrongBank(
        id, question_id, total_wrong_count, total_collect_count,
        title, answer, analysis, difficulty, subject_name, question_type_name, created_at
    )
}

fun PublicWrongBank.toEntity(subjectId: Int, typeId: Int) = PublicWrongEntity(
    id, question_id, total_wrong_count, total_collect_count,
    title, answer, analysis, difficulty, subjectId, subject_name, typeId, question_type_name, created_at
)

@Entity(
    tableName = "private_wrongs",
    indices = [Index("user_id"), Index("subject_id"), Index("question_type_id"), Index("question_id")]
)
data class PrivateWrongEntity(
    @PrimaryKey val id: Int,
    val user_id: Int,
    val question_id: Int,
    val wrong_count: Int,
    val source: String,
    val personal_note: String?,
    val title: String,
    val answer: String?,
    val analysis: String?,
    val difficulty: Int,
    val subject_id: Int,
    val subject_name: String?,
    val question_type_id: Int,
    val question_type_name: String?,
    val created_at: String?
) {
    fun toModel() = UserPrivateWrong(
        id, user_id, question_id, wrong_count, source, personal_note,
        title, answer, analysis, difficulty, subject_name, question_type_name, created_at
    )
}

fun UserPrivateWrong.toEntity(subjectId: Int, typeId: Int) = PrivateWrongEntity(
    id, user_id, question_id, wrong_count, source, personal_note,
    title, answer, analysis, difficulty, subjectId, subject_name, typeId, question_type_name, created_at
)
