/**
 * 全局状态，对应 Web 端 AuthContext + QuestionFilterContext
 */
const { getMe } = require('../api/auth')
const { getSubjects, getSubjectQuestionTypes } = require('../api/questions')
const { AUTH_TOKEN_KEY, DEFAULT_TOKEN } = require('../utils/constants')
const { setAuthToken, getAuthToken } = require('../utils/request')

function createAppStore() {
  const listeners = []

  const state = {
    user: null,
    authLoading: true,
    sessionKey: 0,
    selectedSubject: null,
    selectedQuestionType: 0,
    subjects: [],
    questionTypes: [],
    typesLoading: false,
    typeCountVersion: 0,
  }

  function notify() {
    listeners.forEach((fn) => {
      try {
        fn(getSnapshot())
      } catch (e) {
        console.error(e)
      }
    })
  }

  function getSnapshot() {
    return {
      ...state,
      isAdmin: !!(state.user && state.user.role === 'admin'),
      token: getAuthToken(),
    }
  }

  function subscribe(fn) {
    listeners.push(fn)
    return () => {
      const i = listeners.indexOf(fn)
      if (i >= 0) listeners.splice(i, 1)
    }
  }

  async function refreshUser() {
    state.authLoading = true
    notify()
    try {
      const res = await getMe()
      if (res.code === 200 && res.data && res.data.user) {
        state.user = res.data.user
      } else {
        state.user = null
      }
    } catch (e) {
      state.user = null
    }
    state.authLoading = false
    notify()
  }

  async function switchToken(token) {
    setAuthToken(token)
    state.sessionKey += 1
    await refreshUser()
    if (state.selectedSubject) {
      await loadQuestionTypes(state.selectedSubject)
    }
  }

  async function loadSubjects() {
    try {
      const res = await getSubjects()
      if (res.code === 200 && res.data && res.data.subjects) {
        state.subjects = res.data.subjects
        if (state.selectedSubject == null && state.subjects.length) {
          await onSubjectChange(state.subjects[0].id)
        } else {
          notify()
        }
      }
    } catch (e) {
      console.error(e)
      notify()
    }
  }

  async function onSubjectChange(subjectId) {
    state.selectedSubject = subjectId
    state.selectedQuestionType = 0
    notify()
    await loadQuestionTypes(subjectId)
  }

  function onQuestionTypeChange(typeId) {
    state.selectedQuestionType = typeId
    notify()
  }

  async function loadQuestionTypes(subjectId) {
    state.typesLoading = true
    notify()
    try {
      const res = await getSubjectQuestionTypes(subjectId)
      if (res.code === 200 && res.data && res.data.question_types) {
        state.questionTypes = res.data.question_types
      }
    } catch (e) {
      console.error(e)
    }
    state.typesLoading = false
    notify()
  }

  function refreshTypeCounts() {
    state.typeCountVersion += 1
    if (state.selectedSubject) {
      loadQuestionTypes(state.selectedSubject)
    } else {
      notify()
    }
  }

  async function bootstrap() {
    if (!wx.getStorageSync(AUTH_TOKEN_KEY)) {
      setAuthToken(DEFAULT_TOKEN)
    }
    await refreshUser()
    await loadSubjects()
  }

  return {
    getSnapshot,
    subscribe,
    bootstrap,
    refreshUser,
    switchToken,
    loadSubjects,
    onSubjectChange,
    onQuestionTypeChange,
    loadQuestionTypes,
    refreshTypeCounts,
  }
}

module.exports = { createAppStore }
