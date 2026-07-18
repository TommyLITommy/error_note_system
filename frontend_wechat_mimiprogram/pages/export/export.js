const { getSubjects, getSubjectQuestionTypes } = require('../../api/questions')
const { downloadWrongQuestionsPdf } = require('../../api/export')

Page({
  data: {
    isAdmin: false,
    subjects: [],
    questionTypes: [],
    subjectIndex: 0,
    typeIndex: 0,
    typeOptions: [{ id: 0, name: '全部题型（混合）' }],
    sourceOptions: [
      { value: 'private', label: '个人错题' },
      { value: 'public', label: '公共错题' },
      { value: 'mixed', label: '个人+公共混合' },
    ],
    sourceIndex: 0,
    count: 10,
    shuffle: false,
    exporting: false,
  },

  onShow() {
    const snap = getApp().getStore().getSnapshot()
    const isAdmin = snap.isAdmin
    const sourceOptions = isAdmin
      ? [{ value: 'public', label: '公共错题' }]
      : [
          { value: 'private', label: '个人错题' },
          { value: 'public', label: '公共错题' },
          { value: 'mixed', label: '个人+公共混合' },
        ]
    this.setData({
      isAdmin,
      sourceOptions,
      sourceIndex: 0,
    })
    this.loadSubjects(snap)
  },

  async loadSubjects(snap) {
    let subjects = snap.subjects || []
    if (!subjects.length) {
      try {
        const res = await getSubjects()
        subjects = (res.data && res.data.subjects) || []
      } catch (e) {
        subjects = []
      }
    }
    let subjectIndex = 0
    if (snap.selectedSubject) {
      const idx = subjects.findIndex((s) => s.id === snap.selectedSubject)
      if (idx >= 0) subjectIndex = idx
    }
    this.setData({ subjects, subjectIndex }, () => this.loadTypes(snap.selectedQuestionType))
  },

  async loadTypes(preferredTypeId) {
    const { subjects, subjectIndex } = this.data
    const subject = subjects[subjectIndex]
    if (!subject) {
      this.setData({
        questionTypes: [],
        typeOptions: [{ id: 0, name: '全部题型（混合）' }],
        typeIndex: 0,
      })
      return
    }
    try {
      const res = await getSubjectQuestionTypes(subject.id)
      const questionTypes = (res.data && res.data.question_types) || []
      const typeOptions = [{ id: 0, name: '全部题型（混合）' }, ...questionTypes]
      let typeIndex = 0
      if (preferredTypeId && preferredTypeId > 0) {
        const idx = typeOptions.findIndex((t) => t.id === preferredTypeId)
        if (idx >= 0) typeIndex = idx
      }
      this.setData({ questionTypes, typeOptions, typeIndex })
    } catch (e) {
      this.setData({
        questionTypes: [],
        typeOptions: [{ id: 0, name: '全部题型（混合）' }],
        typeIndex: 0,
      })
    }
  },

  onSubjectChange(e) {
    this.setData({ subjectIndex: Number(e.detail.value) }, () => this.loadTypes(0))
  },

  onTypeChange(e) {
    this.setData({ typeIndex: Number(e.detail.value) })
  },

  onSourceChange(e) {
    this.setData({ sourceIndex: Number(e.detail.value) })
  },

  onCountInput(e) {
    let n = parseInt(e.detail.value, 10)
    if (Number.isNaN(n)) n = 10
    if (n < 1) n = 1
    if (n > 50) n = 50
    this.setData({ count: n })
  },

  onShuffleChange(e) {
    this.setData({ shuffle: !!e.detail.value })
  },

  async onExport() {
    if (this.data.exporting) return
    const { subjects, subjectIndex, typeOptions, typeIndex, sourceOptions, sourceIndex, count, shuffle } =
      this.data
    const subject = subjects[subjectIndex]
    if (!subject) {
      wx.showToast({ title: '请选择科目', icon: 'none' })
      return
    }
    const typeId = (typeOptions[typeIndex] && typeOptions[typeIndex].id) || 0
    const source = sourceOptions[sourceIndex].value

    this.setData({ exporting: true })
    try {
      await downloadWrongQuestionsPdf({
        subject_id: subject.id,
        source,
        question_type_id: typeId > 0 ? typeId : null,
        count,
        shuffle,
      })
      wx.showToast({ title: '导出成功', icon: 'success' })
    } catch (e) {
      /* toast in export api */
    }
    this.setData({ exporting: false })
  },
})
