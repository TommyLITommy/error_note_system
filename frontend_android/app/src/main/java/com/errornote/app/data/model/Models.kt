package com.errornote.app.data.model

/**
 * 统一 API 响应包装，与 Web 端 types/index.ts 中的 ApiResponse 一致。
 * 后端所有接口均返回 { code, message, data } 结构。
 */
data class ApiResponse<T>(
    val code: Int,
    val message: String,
    val data: T?
)

/** 科目实体，对应 subjects 表 */
data class Subject(
    val id: Int,
    val name: String,
    val icon: String?,
    val sort_order: Int,
    val created_at: String?
)

/** 题型实体，对应 question_types 表 */
data class QuestionType(
    val id: Int,
    val subject_id: Int,
    val name: String,
    val description: String?,
    val sort_order: Int,
    val created_at: String?,
    val question_count: Int? = null,
    val user_id: Int? = null,
    val is_custom: Boolean? = null,
) {
    val isCustom: Boolean get() = is_custom == true || user_id != null
}

/** 公共错题库条目 */
data class PublicWrongBank(
    val id: Int,
    val question_id: Int,
    val total_wrong_count: Int,
    val total_collect_count: Int,
    val title: String,
    val answer: String?,
    val analysis: String?,
    val difficulty: Int,
    val subject_name: String?,
    val question_type_name: String?,
    val created_at: String?
)

/** 个人私有错题条目 */
data class UserPrivateWrong(
    val id: Int,
    val user_id: Int,
    val question_id: Int,
    val wrong_count: Int,
    val source: String,
    val personal_note: String?,
    val title: String,
    val answer: String?,
    val analysis: String?,
    val difficulty: Int,
    val subject_name: String?,
    val question_type_name: String?,
    val created_at: String?
)

/** 当前登录用户，对应 types/auth.ts 中的 CurrentUser */
data class CurrentUser(
    val id: Int,
    val username: String,
    val role: String // "admin" | "guest"
) {
    /** 是否为管理员角色 */
    val isAdmin: Boolean get() = role == "admin"
}

/** 批量导入时的单题草稿，对应 contentHtml.ts 中的 BatchQuestionDraft */
data class BatchQuestionDraft(
    val title: String,
    val answer: String? = null,
    val analysis: String? = null,
    val personal_note: String? = null
)

/** PDF 导出参数，对应 api/export.ts 中的 ExportPdfParams */
data class ExportPdfParams(
    val subject_id: Int,
    val source: String, // private | public | mixed
    val question_type_id: Int? = null,
    val count: Int,
    val shuffle: Boolean = false
)

// ---------- 请求体 DTO ----------

data class QuestionIdBody(val question_id: Int)

data class CollectToPrivateBody(
    val question_id: Int,
    val personal_note: String? = null
)

data class AddPrivateWrongBody(
    val subject_id: Int,
    val question_type_id: Int,
    val title: String,
    val answer: String? = null,
    val analysis: String? = null,
    val difficulty: Int,
    val personal_note: String? = null
)

data class BatchAddPrivateWrongBody(
    val subject_id: Int,
    val question_type_id: Int,
    val difficulty: Int,
    val items: List<BatchQuestionDraft>
)

data class QuestionTypeCreateBody(
    val name: String,
    val description: String? = null
)

data class QuestionTypeUpdateBody(
    val name: String? = null,
    val description: String? = null
)

data class QuestionTypeData(val question_type: QuestionType)

// ---------- 响应 data 字段内部结构 ----------

data class SubjectsData(val subjects: List<Subject>)
data class QuestionTypesData(val question_types: List<QuestionType>)
data class PublicWrongListData(val public_wrongs: List<PublicWrongBank>, val total: Int? = null)
data class PrivateWrongListData(val private_wrongs: List<UserPrivateWrong>, val total: Int? = null)
data class UserData(val user: CurrentUser)
data class BatchAddResultData(val success_count: Int, val total: Int)
