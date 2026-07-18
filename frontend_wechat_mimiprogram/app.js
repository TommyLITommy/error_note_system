/**
 * 小程序入口，对应 Web 端 main.tsx + AuthProvider 挂载
 */
const { createAppStore } = require('./store/appStore')

App({
  onLaunch() {
    this.globalData.store = createAppStore()
    this.globalData.store.bootstrap()
  },

  globalData: {
    /** @type {import('./store/appStore').AppStore} */
    store: null,
  },

  /** 获取全局状态（Auth + Filter），对应 Web 的 useAuth / useQuestionFilter */
  getStore() {
    if (!this.globalData.store) {
      this.globalData.store = createAppStore()
    }
    return this.globalData.store
  },
})
