/** 与后端 seed_users.py 保持一致 */
export const AUTH_TOKEN_KEY = 'error_note_auth_token'

export const ADMIN_TOKEN = 'Bearer error-note-admin-token'

export const USER_ACCOUNTS = [
  { label: '管理员 admin', token: ADMIN_TOKEN, role: 'admin' as const },
  ...Array.from({ length: 10 }, (_, i) => ({
    label: `访客 guest${i + 1}`,
    token: `Bearer error-note-guest-${String(i + 1).padStart(2, '0')}`,
    role: 'guest' as const,
  })),
]

export const DEFAULT_TOKEN = ADMIN_TOKEN
