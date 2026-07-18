const { USER_ACCOUNTS } = require('../../utils/constants')
const {
  createQuestionType,
  updateQuestionType,
  deleteQuestionType,
} = require('../../api/questions')

Page({
  data: {
    accounts: USER_ACCOUNTS,
    token: '',
    userLabel: '',
    isAdmin: false,
    subjects: [],
    questionTypes: [],
    selectedSubject: null,
    selectedQuestionType: 0,
    typesLoading: false,
    subjectIndex: 0,
    accountIndex: 0,
  },

  unsubscribe: null,

  onShow() {
    const store = getApp().getStore()
    if (this.unsubscribe) this.unsubscribe()
    this.unsubscribe = store.subscribe((snap) => this.applySnap(snap))
    this.applySnap(store.getSnapshot())
  },

  onUnload() {
    if (this.unsubscribe) this.unsubscribe()
  },

  applySnap(snap) {
    const accountIndex = Math.max(
      0,
      USER_ACCOUNTS.findIndex((a) => a.token === snap.token)
    )
    const subjectIndex = Math.max(
      0,
      snap.subjects.findIndex((s) => s.id === snap.selectedSubject)
    )
    this.setData({
      token: snap.token,
      userLabel: (USER_ACCOUNTS[accountIndex] && USER_ACCOUNTS[accountIndex].label) || '',
      isAdmin: snap.isAdmin,
      subjects: snap.subjects,
      questionTypes: snap.questionTypes,
      selectedSubject: snap.selectedSubject,
      selectedQuestionType: snap.selectedQuestionType || 0,
      typesLoading: snap.typesLoading,
      subjectIndex,
      accountIndex,
    })
  },

  onAccountChange(e) {
    const index = Number(e.detail.value)
    const account = USER_ACCOUNTS[index]
    if (!account) return
    wx.showLoading({ title: '切换中' })
    getApp()
      .getStore()
      .switchToken(account.token)
      .finally(() => wx.hideLoading())
  },

  onSubjectChange(e) {
    const index = Number(e.detail.value)
    const subject = this.data.subjects[index]
    if (!subject) return
    getApp().getStore().onSubjectChange(subject.id)
  },

  onSelectAllTypes() {
    getApp().getStore().onQuestionTypeChange(0)
  },

  onSelectType(e) {
    const id = Number(e.currentTarget.dataset.id)
    getApp().getStore().onQuestionTypeChange(id)
  },

  onAddType() {
    const subjectId = this.data.selectedSubject
    if (!subjectId) {
      wx.showToast({ title: '请先选择科目', icon: 'none' })
      return
    }
    wx.showModal({
      title: '新增自定义题型',
      editable: true,
      placeholderText: '题型名称',
      success: async (ret) => {
        if (!ret.confirm) return
        const name = (ret.content || '').trim()
        if (!name) {
          wx.showToast({ title: '名称不能为空', icon: 'none' })
          return
        }
        wx.showLoading({ title: '创建中' })
        try {
          const res = await createQuestionType(subjectId, { name })
          if (res.code === 200) {
            wx.showToast({ title: '已创建', icon: 'success' })
            const newId = res.data && res.data.question_type && res.data.question_type.id
            getApp().getStore().refreshTypeCounts()
            if (newId) getApp().getStore().onQuestionTypeChange(newId)
          }
        } finally {
          wx.hideLoading()
        }
      },
    })
  },

  onRenameType(e) {
    const id = Number(e.currentTarget.dataset.id)
    const name = e.currentTarget.dataset.name || ''
    wx.showModal({
      title: '重命名题型',
      editable: true,
      placeholderText: '新名称',
      content: name,
      success: async (ret) => {
        if (!ret.confirm) return
        const next = (ret.content || '').trim()
        if (!next) {
          wx.showToast({ title: '名称不能为空', icon: 'none' })
          return
        }
        wx.showLoading({ title: '保存中' })
        try {
          const res = await updateQuestionType(id, { name: next })
          if (res.code === 200) {
            wx.showToast({ title: '已更新', icon: 'success' })
            getApp().getStore().refreshTypeCounts()
          }
        } finally {
          wx.hideLoading()
        }
      },
    })
  },

  onDeleteType(e) {
    const id = Number(e.currentTarget.dataset.id)
    wx.showModal({
      title: '删除自定义题型',
      content: '若仍有题目引用将无法删除',
      success: async (ret) => {
        if (!ret.confirm) return
        wx.showLoading({ title: '删除中' })
        try {
          const res = await deleteQuestionType(id)
          if (res.code === 200) {
            wx.showToast({ title: '已删除', icon: 'success' })
            if (this.data.selectedQuestionType === id) {
              getApp().getStore().onQuestionTypeChange(0)
            }
            getApp().getStore().refreshTypeCounts()
          }
        } finally {
          wx.hideLoading()
        }
      },
    })
  },

  goBank() {
    wx.switchTab({ url: '/pages/bank/bank' })
  },

  goReview() {
    wx.switchTab({ url: '/pages/review/review' })
  },
})
