const {
  getPrivateWrongList,
  getPublicWrongList,
  contributeToPublic,
  collectToPrivate,
  deletePrivateWrong,
  deletePublicWrong,
} = require('../../api/questions')
const { PAGE_SIZE } = require('../../utils/constants')

Page({
  data: {
    isAdmin: false,
    userId: null,
    activeTab: 'private',
    privateWrongs: [],
    publicWrongs: [],
    loading: false,
    currentPage: 1,
    totalCount: 0,
    privateTabCount: 0,
    publicTabCount: 0,
    filterText: '',
    list: [],
  },

  unsubscribe: null,
  _filterSig: '',

  onShow() {
    const store = getApp().getStore()
    if (this.unsubscribe) this.unsubscribe()
    this.unsubscribe = store.subscribe((snap) => this.onStoreChange(snap))
    this.onStoreChange(store.getSnapshot())
  },

  onHide() {
    if (this.unsubscribe) {
      this.unsubscribe()
      this.unsubscribe = null
    }
  },

  onUnload() {
    if (this.unsubscribe) {
      this.unsubscribe()
      this.unsubscribe = null
    }
  },

  onStoreChange(snap) {
    const isAdmin = snap.isAdmin
    const activeTab = isAdmin ? 'public' : this.data.activeTab
    const subjectName =
      (snap.subjects.find((s) => s.id === snap.selectedSubject) || {}).name || '未选科目'
    const typeName =
      snap.selectedQuestionType > 0
        ? ((snap.questionTypes.find((t) => t.id === snap.selectedQuestionType) || {}).name || '题型')
        : '全部题型'

    const sig = `${snap.sessionKey}-${snap.user && snap.user.id}-${activeTab}-${snap.selectedSubject}-${snap.selectedQuestionType}`
    const filtersChanged = this._filterSig !== sig
    this._filterSig = sig

    this.setData({
      isAdmin,
      userId: snap.user && snap.user.id,
      activeTab,
      filterText: `${subjectName} · ${typeName}`,
    })

    if (filtersChanged) {
      this.setData({ currentPage: 1 }, () => {
        this.reload()
        this.loadTabCounts()
      })
    }
  },

  buildParams(page) {
    const store = getApp().getStore().getSnapshot()
    const params = {
      skip: (page - 1) * PAGE_SIZE,
      limit: PAGE_SIZE,
    }
    if (store.selectedSubject) params.subject_id = store.selectedSubject
    if (store.selectedQuestionType > 0) params.question_type_id = store.selectedQuestionType
    return params
  },

  async loadTabCounts() {
    const store = getApp().getStore().getSnapshot()
    const params = { ...this.buildParams(1), skip: 0, limit: 1 }
    try {
      if (store.isAdmin) {
        const pubRes = await getPublicWrongList(params)
        if (pubRes.code === 200) {
          this.setData({ publicTabCount: pubRes.data.total || 0 })
        }
        return
      }
      const [privRes, pubRes] = await Promise.all([
        getPrivateWrongList(params),
        getPublicWrongList(params),
      ])
      this.setData({
        privateTabCount: (privRes.data && privRes.data.total) || 0,
        publicTabCount: (pubRes.data && pubRes.data.total) || 0,
      })
    } catch (e) {
      console.error(e)
    }
  },

  async reload() {
    const { isAdmin, activeTab, currentPage } = this.data
    const tab = isAdmin ? 'public' : activeTab
    this.setData({ loading: true })
    try {
      if (tab === 'private') {
        const res = await getPrivateWrongList(this.buildParams(currentPage))
        if (res.code === 200) {
          const list = (res.data && res.data.private_wrongs) || []
          const total = (res.data && res.data.total) != null ? res.data.total : list.length
          this.setData({
            privateWrongs: list,
            list,
            totalCount: total,
            privateTabCount: total,
          })
        }
      } else {
        const res = await getPublicWrongList(this.buildParams(currentPage))
        if (res.code === 200) {
          const list = (res.data && res.data.public_wrongs) || []
          const total = (res.data && res.data.total) != null ? res.data.total : list.length
          this.setData({
            publicWrongs: list,
            list,
            totalCount: total,
            publicTabCount: total,
          })
        }
      }
    } catch (e) {
      console.error(e)
    }
    this.setData({ loading: false })
  },

  onPullDownRefresh() {
    Promise.all([this.reload(), this.loadTabCounts(), getApp().getStore().refreshTypeCounts()]).finally(
      () => wx.stopPullDownRefresh()
    )
  },

  onTabChange(e) {
    if (this.data.isAdmin) return
    const activeTab = e.currentTarget.dataset.tab
    this.setData({ activeTab, currentPage: 1 }, () => this.reload())
  },

  onPrev() {
    if (this.data.currentPage <= 1) return
    this.setData({ currentPage: this.data.currentPage - 1 }, () => this.reload())
  },

  onNext() {
    const { currentPage, totalCount } = this.data
    if (currentPage * PAGE_SIZE >= totalCount) return
    this.setData({ currentPage: currentPage + 1 }, () => this.reload())
  },

  goFilter() {
    wx.navigateTo({ url: '/pages/filter/filter' })
  },

  goAdd() {
    wx.navigateTo({ url: '/pages/add/add' })
  },

  goExport() {
    wx.navigateTo({ url: '/pages/export/export' })
  },

  goReview() {
    wx.switchTab({ url: '/pages/review/review' })
  },

  onDetail(e) {
    const { item, displayIndex } = e.detail
    const isPrivate = !this.data.isAdmin && this.data.activeTab === 'private'
    wx.navigateTo({
      url: `/pages/detail/detail?isPrivate=${isPrivate ? 1 : 0}&displayIndex=${displayIndex}`,
      success(res) {
        res.eventChannel.emit('questionData', item)
      },
    })
  },

  async onContribute(e) {
    const item = e.detail.item
    const res = await contributeToPublic(item.question_id)
    if (res.code === 200) {
      wx.showToast({ title: '已贡献到公共库', icon: 'success' })
      this.reload()
      this.loadTabCounts()
      getApp().getStore().refreshTypeCounts()
    }
  },

  async onCollect(e) {
    const item = e.detail.item
    const res = await collectToPrivate(item.question_id)
    if (res.code === 200) {
      wx.showToast({ title: '已划归到个人库', icon: 'success' })
      this.reload()
      this.loadTabCounts()
      getApp().getStore().refreshTypeCounts()
    }
  },

  onDelete(e) {
    const item = e.detail.item
    const isPrivate = !this.data.isAdmin && this.data.activeTab === 'private'
    wx.showModal({
      title: '确认删除',
      content: isPrivate
        ? '删除后仅移除个人错题，不影响公共库'
        : '删除后仅从公共错题库移除',
      success: async (ret) => {
        if (!ret.confirm) return
        const res = isPrivate
          ? await deletePrivateWrong(item.id)
          : await deletePublicWrong(item.id)
        if (res.code === 200) {
          wx.showToast({ title: '已删除', icon: 'success' })
          this.reload()
          this.loadTabCounts()
          getApp().getStore().refreshTypeCounts()
        }
      },
    })
  },
})
