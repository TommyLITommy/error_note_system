import axios, { AxiosInstance, InternalAxiosRequestConfig } from 'axios'
import { message } from 'antd'
import { AUTH_TOKEN_KEY, DEFAULT_TOKEN } from '../constants/users'

let authToken = localStorage.getItem(AUTH_TOKEN_KEY) || DEFAULT_TOKEN

export function setAuthToken(token: string) {
  authToken = token
}

export function getAuthToken() {
  return authToken
}

const request: AxiosInstance = axios.create({
  baseURL: '/api',
  timeout: 30000,
  headers: {
    'Content-Type': 'application/json',
  },
})

request.interceptors.request.use(
  (config: InternalAxiosRequestConfig) => {
    if (config.headers) {
      config.headers.Authorization = authToken
    }
    return config
  },
  (error) => Promise.reject(error)
)

request.interceptors.response.use(
  (response) => {
    const { data } = response
    if (data.code !== 200) {
      message.error(data.message || '请求失败')
    }
    return data
  },
  (error) => {
    if (error.response) {
      const status = error.response.status
      const detail = error.response.data?.detail || error.response.data?.message
      if (status === 403) {
        message.error(detail || '无权限或 Token 无效')
      } else if (status === 429) {
        message.error('请求过于频繁，请稍后再试')
      } else {
        message.error(detail || '服务器错误')
      }
    } else {
      message.error('网络请求失败')
    }
    return Promise.reject(error)
  }
)

export default request
