import request from '../utils/request'
import { ApiResponse, Subject, QuestionType, PublicWrongBank, UserPrivateWrong } from '../types'

// 科目相关
export const getSubjects = (): Promise<ApiResponse<{ subjects: Subject[] }>> => {
  return request.get('/questions/subjects')
}

export const getSubjectQuestionTypes = (subjectId: number): Promise<ApiResponse<{ question_types: QuestionType[] }>> => {
  return request.get(`/questions/subjects/${subjectId}/types`)
}

export const createQuestionType = (
  subjectId: number,
  data: { name: string; description?: string }
): Promise<ApiResponse<{ question_type: QuestionType }>> => {
  return request.post(`/questions/subjects/${subjectId}/types`, data)
}

export const updateQuestionType = (
  typeId: number,
  data: { name?: string; description?: string }
): Promise<ApiResponse<{ question_type: QuestionType }>> => {
  return request.put(`/questions/question-types/${typeId}`, data)
}

export const deleteQuestionType = (typeId: number): Promise<ApiResponse> => {
  return request.delete(`/questions/question-types/${typeId}`)
}

export const getQuestionTypeCount = (questionTypeId: number): Promise<ApiResponse<{ count: number }>> => {
  return request.get(`/questions/question-types/${questionTypeId}/count`)
}

// 题目相关
export const createQuestion = (data: {
  subject_id: number
  question_type_id: number
  title: string
  answer?: string
  analysis?: string
  difficulty: number
  is_public?: boolean
}): Promise<ApiResponse> => {
  return request.post('/questions/', data)
}

// 公共错题库
export const getPublicWrongList = (params?: {
  subject_id?: number
  question_type_id?: number
  skip?: number
  limit?: number
}): Promise<ApiResponse<{ public_wrongs: PublicWrongBank[]; total?: number }>> => {
  return request.get('/questions/public-wrong', { params })
}

export const contributeToPublic = (questionId: number): Promise<ApiResponse> => {
  return request.post('/questions/contribute-to-public', { question_id: questionId })
}

// 个人私有错题
export const getPrivateWrongList = (params?: {
  subject_id?: number
  question_type_id?: number
  skip?: number
  limit?: number
}): Promise<ApiResponse<{ private_wrongs: UserPrivateWrong[]; total?: number }>> => {
  return request.get('/questions/private-wrong', { params })
}

export const collectToPrivate = (questionId: number, personalNote?: string): Promise<ApiResponse> => {
  return request.post('/questions/collect-to-private', {
    question_id: questionId,
    personal_note: personalNote,
  })
}

export const addPrivateWrong = (data: {
  subject_id: number
  question_type_id: number
  title: string
  answer?: string
  analysis?: string
  difficulty: number
  personal_note?: string
}): Promise<ApiResponse> => {
  return request.post('/questions/add-private-wrong', data)
}

export const repairOrphanWrongs = (): Promise<ApiResponse<{ repaired: number }>> => {
  return request.post('/questions/repair-orphan-wrongs')
}

export const batchAddPrivateWrong = (data: {
  subject_id: number
  question_type_id: number
  difficulty: number
  items: Array<{
    title: string
    answer?: string
    analysis?: string
    personal_note?: string
  }>
}): Promise<ApiResponse<{ success_count: number; total: number }>> => {
  return request.post('/questions/batch-add-private-wrong', data)
}

export const deletePrivateWrong = (wrongId: number): Promise<ApiResponse> => {
  return request.delete(`/questions/private-wrong/${wrongId}`)
}

export const deletePublicWrong = (wrongId: number): Promise<ApiResponse> => {
  return request.delete(`/questions/public-wrong/${wrongId}`)
}
