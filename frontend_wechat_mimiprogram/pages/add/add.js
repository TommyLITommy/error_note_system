const { addPrivateWrong, batchAddPrivateWrong, getSubjectQuestionTypes } = require('../../api/questions')
const { DIFFICULTY_OPTIONS } = require('../../utils/constants')
const { hasContent, parseBatchText, parseBatchJson } = require('../../utils/contentHtml')

const BATCH_TEXT_EXAMPLE = `第一题题干内容（可多行）
【答案】参考答案
【解析】可选解析
【笔记】可选个人笔记
---
第二题题干
【答案】第二题答案`

const BATCH_JSON_EXAMPLE = `[
  {
    "title": "题目一",
    "answer": "答案一",
    "analysis": "解析一"
  },
  {
    "title": "题目二",
    "answer": "答案二"
  }
]`

Page({
  data: {
    mainTab: 'single',
    batchMode: 'text',
    subjects: [],
    questionTypes: [],
    subjectIndex: 0,
    typeIndex: 0,
    difficultyIndex: 2,
    difficultyOptions: DIFFICULTY_OPTIONS,
    title: '',
    answer: '',
    analysis: '',
    personalNote: '',
    batchText: '',
    batchJson: '',
    batchPreviewCount: 0,
    batchTextExample: BATCH_TEXT_EXAMPLE,
    batchJsonExample: BATCH_JSON_EXAMPLE,
    submitting: false,
  },

  onShow() {
    const snap = getApp().getStore().getSnapshot()
    const subjects = snap.subjects || []
    let subjectIndex = 0
    if (snap.selectedSubject) {
      const idx = subjects.findIndex((s) => s.id === snap.selectedSubject)
      if (idx >= 0) subjectIndex = idx
    }
    this.setData({ subjects, subjectIndex }, () => this.loadTypes())
  },

  async loadTypes() {
    const { subjects, subjectIndex } = this.data
    const subject = subjects[subjectIndex]
    if (!subject) {
      this.setData({ questionTypes: [], typeIndex: 0 })
      return
    }
    try {
      const res = await getSubjectQuestionTypes(subject.id)
      const types = (res.data && res.data.question_types) || []
      this.setData({ questionTypes: types, typeIndex: 0 })
    } catch (e) {
      this.setData({ questionTypes: [], typeIndex: 0 })
    }
  },

  onMainTab(e) {
    this.setData({ mainTab: e.currentTarget.dataset.tab })
  },

  onBatchMode(e) {
    this.setData({ batchMode: e.currentTarget.dataset.mode })
  },

  onSubjectChange(e) {
    this.setData({ subjectIndex: Number(e.detail.value) }, () => this.loadTypes())
  },

  onTypeChange(e) {
    this.setData({ typeIndex: Number(e.detail.value) })
  },

  onDifficultyChange(e) {
    this.setData({ difficultyIndex: Number(e.detail.value) })
  },

  onInput(e) {
    const field = e.currentTarget.dataset.field
    this.setData({ [field]: e.detail.value })
  },

  onBatchTextInput(e) {
    const batchText = e.detail.value
    let batchPreviewCount = 0
    try {
      batchPreviewCount = parseBatchText(batchText).length
    } catch (err) {
      batchPreviewCount = 0
    }
    this.setData({ batchText, batchPreviewCount })
  },

  onBatchJsonInput(e) {
    const batchJson = e.detail.value
    let batchPreviewCount = 0
    try {
      batchPreviewCount = parseBatchJson(batchJson).length
    } catch (err) {
      batchPreviewCount = 0
    }
    this.setData({ batchJson, batchPreviewCount })
  },

  fillTextExample() {
    this.onBatchTextInput({ detail: { value: BATCH_TEXT_EXAMPLE } })
  },

  fillJsonExample() {
    this.onBatchJsonInput({ detail: { value: BATCH_JSON_EXAMPLE } })
  },

  getCommonFields() {
    const { subjects, subjectIndex, questionTypes, typeIndex, difficultyOptions, difficultyIndex } =
      this.data
    const subject = subjects[subjectIndex]
    const qType = questionTypes[typeIndex]
    const difficulty = difficultyOptions[difficultyIndex]
    if (!subject) {
      wx.showToast({ title: '请选择科目', icon: 'none' })
      return null
    }
    if (!qType) {
      wx.showToast({ title: '请选择题型', icon: 'none' })
      return null
    }
    return {
      subject_id: subject.id,
      question_type_id: qType.id,
      difficulty: difficulty ? difficulty.value : 3,
    }
  },

  async submitSingle() {
    const common = this.getCommonFields()
    if (!common) return
    const { title, answer, analysis, personalNote } = this.data
    if (!hasContent(title)) {
      wx.showToast({ title: '请填写题干', icon: 'none' })
      return
    }
    this.setData({ submitting: true })
    try {
      const res = await addPrivateWrong({
        ...common,
        title,
        answer: answer || undefined,
        analysis: analysis || undefined,
        personal_note: personalNote || undefined,
      })
      if (res.code === 200) {
        wx.showToast({ title: '添加成功', icon: 'success' })
        getApp().getStore().refreshTypeCounts()
        setTimeout(() => wx.navigateBack(), 500)
      }
    } catch (e) {
      /* toast in request */
    }
    this.setData({ submitting: false })
  },

  async submitBatch() {
    const common = this.getCommonFields()
    if (!common) return
    const { batchMode, batchText, batchJson } = this.data
    let items = []
    try {
      if (batchMode === 'text') items = parseBatchText(batchText)
      else items = parseBatchJson(batchJson)
    } catch (e) {
      wx.showToast({ title: (e && e.message) || '解析失败', icon: 'none' })
      return
    }
    if (!items.length) {
      wx.showToast({ title: '没有可导入的题目', icon: 'none' })
      return
    }
    if (items.length > 50) {
      wx.showToast({ title: '单次最多 50 题', icon: 'none' })
      return
    }
    this.setData({ submitting: true })
    try {
      const res = await batchAddPrivateWrong({
        ...common,
        items,
      })
      if (res.code === 200) {
        const n =
          (res.data && (res.data.success_count || res.data.count)) || items.length
        wx.showToast({ title: `已导入 ${n} 题`, icon: 'success' })
        getApp().getStore().refreshTypeCounts()
        setTimeout(() => wx.navigateBack(), 500)
      }
    } catch (e) {
      /* toast in request */
    }
    this.setData({ submitting: false })
  },

  onSubmit() {
    if (this.data.submitting) return
    if (this.data.mainTab === 'single') this.submitSingle()
    else this.submitBatch()
  },
})
