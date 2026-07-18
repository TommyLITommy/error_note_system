/**
 * PDF 导出，对应 frontend/src/api/export.ts
 * 小程序：下载到本地后用 wx.openDocument 打开
 */
const { API_BASE_URL } = require('../utils/constants')
const { getAuthToken } = require('../utils/request')

/**
 * @param {{ subject_id: number, source: string, question_type_id?: number|null, count: number, shuffle?: boolean }} params
 */
function downloadWrongQuestionsPdf(params) {
  const url = `${API_BASE_URL}questions/export/pdf`
  const filePath = `${wx.env.USER_DATA_PATH}/错题导出_${Date.now()}.pdf`

  return new Promise((resolve, reject) => {
    wx.showLoading({ title: '导出中…', mask: true })
    wx.request({
      url,
      method: 'POST',
      data: params,
      responseType: 'arraybuffer',
      header: {
        'Content-Type': 'application/json',
        Authorization: getAuthToken(),
      },
      success(res) {
        wx.hideLoading()
        if (res.statusCode < 200 || res.statusCode >= 300) {
          let msg = '导出失败'
          try {
            const text = String.fromCharCode.apply(null, new Uint8Array(res.data))
            const json = JSON.parse(text)
            msg = json.message || json.detail || msg
          } catch (e) { /* ignore */ }
          wx.showToast({ title: String(msg).slice(0, 40), icon: 'none' })
          reject(new Error(msg))
          return
        }

        const header = String((res.header && (res.header['Content-Type'] || res.header['content-type'])) || '')
        const bytes = new Uint8Array(res.data)
        const isPdf =
          header.includes('application/pdf') ||
          (bytes.length >= 4 &&
            String.fromCharCode(bytes[0], bytes[1], bytes[2], bytes[3]) === '%PDF')

        if (!isPdf) {
          wx.showToast({ title: '导出失败', icon: 'none' })
          reject(new Error('导出失败：非 PDF 响应'))
          return
        }

        const fs = wx.getFileSystemManager()
        fs.writeFile({
          filePath,
          data: res.data,
          success() {
            wx.openDocument({
              filePath,
              fileType: 'pdf',
              showMenu: true,
              success: () => resolve(filePath),
              fail: (err) => {
                wx.showToast({ title: '打开 PDF 失败', icon: 'none' })
                reject(err)
              },
            })
          },
          fail(err) {
            wx.showToast({ title: '保存 PDF 失败', icon: 'none' })
            reject(err)
          },
        })
      },
      fail(err) {
        wx.hideLoading()
        wx.showToast({ title: '网络请求失败', icon: 'none' })
        reject(err)
      },
    })
  })
}

module.exports = { downloadWrongQuestionsPdf }
