/**
 * HTTP 封装，对应 Web 端 utils/request.ts
 */
const { API_BASE_URL, AUTH_TOKEN_KEY, DEFAULT_TOKEN } = require('./constants')

function getAuthToken() {
  return wx.getStorageSync(AUTH_TOKEN_KEY) || DEFAULT_TOKEN
}

function setAuthToken(token) {
  wx.setStorageSync(AUTH_TOKEN_KEY, token)
}

/**
 * @param {{ url: string, method?: string, data?: any, header?: object, responseType?: string }} options
 */
function request(options) {
  const { url, method = 'GET', data, header = {}, responseType } = options
  const fullUrl = url.startsWith('http') ? url : `${API_BASE_URL}${url.replace(/^\//, '')}`

  return new Promise((resolve, reject) => {
    wx.request({
      url: fullUrl,
      method,
      data,
      responseType: responseType || 'text',
      header: {
        'Content-Type': 'application/json',
        Authorization: getAuthToken(),
        ...header,
      },
      success(res) {
        const status = res.statusCode
        if (status === 403) {
          wx.showToast({ title: '无权限或 Token 无效', icon: 'none' })
          reject(new Error('无权限或 Token 无效'))
          return
        }
        if (status === 429) {
          wx.showToast({ title: '请求过于频繁', icon: 'none' })
          reject(new Error('请求过于频繁'))
          return
        }
        if (status < 200 || status >= 300) {
          const msg =
            (res.data && (res.data.message || res.data.detail)) || `请求失败(${status})`
          wx.showToast({ title: String(msg).slice(0, 40), icon: 'none' })
          reject(new Error(msg))
          return
        }

        // PDF 二进制
        if (responseType === 'arraybuffer') {
          resolve(res.data)
          return
        }

        const body = res.data
        if (body && typeof body === 'object' && 'code' in body) {
          if (body.code !== 200) {
            wx.showToast({ title: body.message || '请求失败', icon: 'none' })
          }
          resolve(body)
          return
        }
        resolve(body)
      },
      fail(err) {
        wx.showToast({ title: '网络请求失败', icon: 'none' })
        reject(err)
      },
    })
  })
}

function get(url, data) {
  return request({ url, method: 'GET', data })
}

function post(url, data) {
  return request({ url, method: 'POST', data })
}

function put(url, data) {
  return request({ url, method: 'PUT', data })
}

function del(url) {
  return request({ url, method: 'DELETE' })
}

module.exports = {
  getAuthToken,
  setAuthToken,
  request,
  get,
  post,
  put,
  del,
}
