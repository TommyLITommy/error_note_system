/**
 * 常量，对应 Web 端 constants/users.ts + difficulty.ts
 */

/** 后端 API 基址（末尾带 /api/）
 * - 微信开发者工具：可填 http://127.0.0.1:8000/api/
 * - 真机预览：改为电脑局域网 IP，如 http://192.168.1.8:8000/api/
 * 并在开发者工具中关闭「校验合法域名、web-view…」
 */
const API_BASE_URL = 'http://127.0.0.1:8000/api/'

const AUTH_TOKEN_KEY = 'error_note_auth_token'
const ADMIN_TOKEN = 'Bearer error-note-admin-token'

const USER_ACCOUNTS = [
  { label: '管理员 admin', token: ADMIN_TOKEN, role: 'admin' },
  ...Array.from({ length: 10 }, (_, i) => ({
    label: `访客 guest${i + 1}`,
    token: `Bearer error-note-guest-${String(i + 1).padStart(2, '0')}`,
    role: 'guest',
  })),
]

const DEFAULT_TOKEN = ADMIN_TOKEN
const PAGE_SIZE = 10
const REVIEW_LIMIT = 500

const DIFFICULTY_LABELS = ['', '简单', '较易', '中等', '较难', '困难']
const DIFFICULTY_OPTIONS = [
  { value: 1, label: '1 - 简单' },
  { value: 2, label: '2 - 较易' },
  { value: 3, label: '3 - 中等' },
  { value: 4, label: '4 - 较难' },
  { value: 5, label: '5 - 困难' },
]

module.exports = {
  API_BASE_URL,
  AUTH_TOKEN_KEY,
  ADMIN_TOKEN,
  USER_ACCOUNTS,
  DEFAULT_TOKEN,
  PAGE_SIZE,
  REVIEW_LIMIT,
  DIFFICULTY_LABELS,
  DIFFICULTY_OPTIONS,
}
