/**
 * 错题 API，对应 frontend/src/api/questions.ts
 */
const { get, post, put, del } = require('../utils/request')

function getSubjects() {
  return get('questions/subjects')
}

function getSubjectQuestionTypes(subjectId) {
  return get(`questions/subjects/${subjectId}/types`)
}

function createQuestionType(subjectId, data) {
  return post(`questions/subjects/${subjectId}/types`, data)
}

function updateQuestionType(typeId, data) {
  return put(`questions/question-types/${typeId}`, data)
}

function deleteQuestionType(typeId) {
  return del(`questions/question-types/${typeId}`)
}

function getPublicWrongList(params = {}) {
  return get('questions/public-wrong', params)
}

function getPrivateWrongList(params = {}) {
  return get('questions/private-wrong', params)
}

function contributeToPublic(questionId) {
  return post('questions/contribute-to-public', { question_id: questionId })
}

function collectToPrivate(questionId, personalNote) {
  return post('questions/collect-to-private', {
    question_id: questionId,
    personal_note: personalNote,
  })
}

function addPrivateWrong(data) {
  return post('questions/add-private-wrong', data)
}

function batchAddPrivateWrong(data) {
  return post('questions/batch-add-private-wrong', data)
}

function deletePrivateWrong(wrongId) {
  return del(`questions/private-wrong/${wrongId}`)
}

function deletePublicWrong(wrongId) {
  return del(`questions/public-wrong/${wrongId}`)
}

module.exports = {
  getSubjects,
  getSubjectQuestionTypes,
  createQuestionType,
  updateQuestionType,
  deleteQuestionType,
  getPublicWrongList,
  getPrivateWrongList,
  contributeToPublic,
  collectToPrivate,
  addPrivateWrong,
  batchAddPrivateWrong,
  deletePrivateWrong,
  deletePublicWrong,
}
