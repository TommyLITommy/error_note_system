const { getPrivateWrongList, getPublicWrongList } = require('../../api/questions')
const { REVIEW_LIMIT } = require('../../utils/constants')
const { formatElapsed, toRichTextHtml } = require('../../utils/contentHtml')

Page({
  data: {
    isAdmin: false,
    source: 'private',
    loading: false,
    questions: [],
    currentIndex: 0,
    showAnswer: false,
    elapsed: '00:00',
    filterHint: '',
    current: null,
    titleHtml: '',
    answerHtml: '',
    analysisHtml: '',
    personalNote: '',
    progress: 0,
  },

  unsubscribe: null,
  timer: null,
  elapsedSeconds: 0,
  _loadKey: '',

  onShow() {
    const store = getApp().getStore()
    if (this.unsubscribe) this.unsubscribe()
    this.unsubscribe = store.subscribe((snap) => this.onStoreChange(snap))
    this.onStoreChange(store.getSnapshot())
  },

  onHide() {
    this.clearTimer()
    if (this.unsubscribe) {
      this.unsubscribe()
      this.unsubscribe = null
    }
  },

  onUnload() {
    this.clearTimer()
    if (this.unsubscribe) {
      this.unsubscribe()
      this.unsubscribe = null
    }
  },

  onStoreChange(snap) {
    const source = snap.isAdmin ? 'public' : this.data.source
    const key = `${snap.sessionKey}-${snap.selectedSubject}-${snap.selectedQuestionType}-${source}`
    this.setData({
      isAdmin: snap.isAdmin,
      source,
      filterHint: snap.selectedSubject
        ? `当前筛选：科目 ID ${snap.selectedSubject}${
            snap.selectedQuestionType > 0 ? ` · 题型 ID ${snap.selectedQuestionType}` : ' · 全部题型'
          }`
        : '请先在筛选页选择科目',
    })
    if (this._loadKey !== key) {
      this._loadKey = key
      this.loadQuestions()
    }
  },

  async loadQuestions() {
    const store = getApp().getStore().getSnapshot()
    if (!store.selectedSubject) {
      this.setData({ questions: [], current: null, loading: false })
      this.clearTimer()
      return
    }
    this.setData({ loading: true })
    this.clearTimer()
    const params = {
      subject_id: store.selectedSubject,
      skip: 0,
      limit: REVIEW_LIMIT,
    }
    if (store.selectedQuestionType > 0) params.question_type_id = store.selectedQuestionType

    try {
      const source = store.isAdmin ? 'public' : this.data.source
      let list = []
      if (source === 'private') {
        const res = await getPrivateWrongList(params)
        if (res.code === 200) list = (res.data && res.data.private_wrongs) || []
      } else {
        const res = await getPublicWrongList(params)
        if (res.code === 200) list = (res.data && res.data.public_wrongs) || []
      }
      this.setData({ questions: list, currentIndex: 0, showAnswer: false }, () => {
        this.applyCurrent()
        this.startTimer()
      })
    } catch (e) {
      this.setData({ questions: [], current: null })
    }
    this.setData({ loading: false })
  },

  applyCurrent() {
    const { questions, currentIndex, showAnswer } = this.data
    const current = questions[currentIndex] || null
    this.setData({
      current,
      titleHtml: current ? toRichTextHtml(current.title) : '',
      answerHtml: current && showAnswer ? toRichTextHtml(current.answer || '（暂无答案）') : '',
      analysisHtml: current && showAnswer && current.analysis ? toRichTextHtml(current.analysis) : '',
      personalNote: (current && current.personal_note) || '',
      progress: questions.length ? Math.round(((currentIndex + 1) / questions.length) * 100) : 0,
    })
  },

  startTimer() {
    this.clearTimer()
    this.elapsedSeconds = 0
    this.setData({ elapsed: '00:00' })
    this.timer = setInterval(() => {
      this.elapsedSeconds += 1
      this.setData({ elapsed: formatElapsed(this.elapsedSeconds) })
    }, 1000)
  },

  clearTimer() {
    if (this.timer) {
      clearInterval(this.timer)
      this.timer = null
    }
  },

  onSourceChange(e) {
    if (this.data.isAdmin) return
    this.setData({ source: e.currentTarget.dataset.source }, () => this.loadQuestions())
  },

  toggleAnswer() {
    this.setData({ showAnswer: !this.data.showAnswer }, () => this.applyCurrent())
  },

  goPrev() {
    if (this.data.currentIndex <= 0) return
    this.setData({ currentIndex: this.data.currentIndex - 1, showAnswer: false }, () => {
      this.applyCurrent()
      this.startTimer()
    })
  },

  goNext() {
    const { currentIndex, questions } = this.data
    if (currentIndex >= questions.length - 1) return
    this.setData({ currentIndex: currentIndex + 1, showAnswer: false }, () => {
      this.applyCurrent()
      this.startTimer()
    })
  },

  goFilter() {
    wx.navigateTo({ url: '/pages/filter/filter' })
  },

  goExport() {
    wx.navigateTo({ url: '/pages/export/export' })
  },

  onRefresh() {
    this.loadQuestions()
  },
})
