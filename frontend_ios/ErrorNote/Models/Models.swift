import Foundation

// MARK: - 统一 API 响应包装
/// 与 Web 端 `types/index.ts` 中的 ApiResponse 结构一致
struct ApiResponse<T: Decodable>: Decodable {
    let code: Int
    let message: String
    let data: T?
}

// MARK: - 实体模型

/// 科目，对应 subjects 表
struct Subject: Codable, Identifiable {
    let id: Int
    let name: String
    let icon: String?
    let sort_order: Int
    let created_at: String?
}

/// 题型，对应 question_types 表
struct QuestionType: Codable, Identifiable {
    let id: Int
    let subject_id: Int
    let name: String
    let description: String?
    let sort_order: Int
    let created_at: String?
    let question_count: Int?
    let user_id: Int?
    let is_custom: Bool?

    var isCustom: Bool { is_custom == true || user_id != nil }

    init(
        id: Int,
        subject_id: Int,
        name: String,
        description: String?,
        sort_order: Int,
        created_at: String?,
        question_count: Int?,
        user_id: Int? = nil,
        is_custom: Bool? = nil
    ) {
        self.id = id
        self.subject_id = subject_id
        self.name = name
        self.description = description
        self.sort_order = sort_order
        self.created_at = created_at
        self.question_count = question_count
        self.user_id = user_id
        self.is_custom = is_custom
    }
}

/// 公共错题库条目
struct PublicWrongBank: Codable, Identifiable {
    let id: Int
    let question_id: Int
    let total_wrong_count: Int
    let total_collect_count: Int
    let title: String
    let answer: String?
    let analysis: String?
    let difficulty: Int
    let subject_name: String?
    let question_type_name: String?
    let created_at: String?
}

/// 个人私有错题条目
struct UserPrivateWrong: Codable, Identifiable {
    let id: Int
    let user_id: Int
    let question_id: Int
    let wrong_count: Int
    let source: String
    let personal_note: String?
    let title: String
    let answer: String?
    let analysis: String?
    let difficulty: Int
    let subject_name: String?
    let question_type_name: String?
    let created_at: String?
}

/// 当前用户，对应 types/auth.ts
struct CurrentUser: Codable {
    let id: Int
    let username: String
    let role: String // admin | guest

    var isAdmin: Bool { role == "admin" }
}

/// 批量导入草稿
struct BatchQuestionDraft: Codable {
    var title: String
    var answer: String?
    var analysis: String?
    var personal_note: String?
}

/// PDF 导出参数
struct ExportPdfParams: Encodable {
    let subject_id: Int
    let source: String
    let question_type_id: Int?
    let count: Int
    let shuffle: Bool
}

// MARK: - 嵌套 data 字段结构

struct SubjectsData: Decodable { let subjects: [Subject] }
struct QuestionTypesData: Decodable { let question_types: [QuestionType] }
struct QuestionTypeData: Decodable { let question_type: QuestionType }

struct QuestionTypeCreateBody: Encodable {
    let name: String
    let description: String?
}

struct QuestionTypeUpdateBody: Encodable {
    let name: String?
    let description: String?
}
struct PublicWrongListData: Decodable {
    let public_wrongs: [PublicWrongBank]
    let total: Int?
}
struct PrivateWrongListData: Decodable {
    let private_wrongs: [UserPrivateWrong]
    let total: Int?
}
struct UserData: Decodable { let user: CurrentUser }

// MARK: - 请求体

struct QuestionIdBody: Encodable { let question_id: Int }

struct AddPrivateWrongBody: Encodable {
    let subject_id: Int
    let question_type_id: Int
    let title: String
    let answer: String?
    let analysis: String?
    let difficulty: Int
    let personal_note: String?
}

struct BatchAddPrivateWrongBody: Encodable {
    let subject_id: Int
    let question_type_id: Int
    let difficulty: Int
    let items: [BatchQuestionDraft]
}

/// 复习模式下的统一题目协议，便于 UI 层多态展示
protocol ReviewQuestion {
    var questionTitle: String { get }
    var questionAnswer: String? { get }
    var questionAnalysis: String? { get }
    var questionDifficulty: Int { get }
    var questionSubjectName: String? { get }
    var questionTypeName: String? { get }
    var questionPersonalNote: String? { get }
}

extension UserPrivateWrong: ReviewQuestion {
    var questionTitle: String { title }
    var questionAnswer: String? { answer }
    var questionAnalysis: String? { analysis }
    var questionDifficulty: Int { difficulty }
    var questionSubjectName: String? { subject_name }
    var questionTypeName: String? { question_type_name }
    var questionPersonalNote: String? { personal_note }
}

extension PublicWrongBank: ReviewQuestion {
    var questionTitle: String { title }
    var questionAnswer: String? { answer }
    var questionAnalysis: String? { analysis }
    var questionDifficulty: Int { difficulty }
    var questionSubjectName: String? { subject_name }
    var questionTypeName: String? { question_type_name }
    var questionPersonalNote: String? { nil }
}
