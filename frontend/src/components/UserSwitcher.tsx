import React from 'react'
import { Select, Spin } from 'antd'
import { UserOutlined, CrownOutlined } from '@ant-design/icons'
import { useAuth } from '../contexts/AuthContext'
import { AUTH_TOKEN_KEY, USER_ACCOUNTS } from '../constants/users'
import { getAuthToken } from '../utils/request'
import { userAvatarAdmin, userAvatarDefault } from '../styles/ui'

const UserSwitcher: React.FC<{ collapsed?: boolean }> = ({ collapsed }) => {
  const { user, loading, switchToken } = useAuth()
  const currentToken = localStorage.getItem(AUTH_TOKEN_KEY) || getAuthToken()
  const isAdmin = user?.role === 'admin'
  const avatarClass = isAdmin ? userAvatarAdmin : userAvatarDefault

  if (collapsed) {
    return (
      <div className="flex justify-center px-3 pb-3">
        <div className={avatarClass} title={user?.username}>
          {isAdmin ? <CrownOutlined /> : <UserOutlined />}
        </div>
      </div>
    )
  }

  return (
    <div className="mx-3 mb-3 rounded-2xl border border-indigo-100/80 bg-gradient-to-br from-indigo-50/90 to-violet-50/70 p-3 shadow-sm">
      <div className="mb-1.5 text-[11px] font-semibold tracking-wider text-slate-400 uppercase">
        当前账号
      </div>
      {loading ? (
        <div className="py-1">
          <Spin size="small" />
        </div>
      ) : (
        <div className="mb-2.5 flex items-center gap-2.5">
          <div className={avatarClass}>
            {isAdmin ? <CrownOutlined /> : (user?.username?.[0] ?? <UserOutlined />)}
          </div>
          <div className="min-w-0 flex-1">
            <div className="truncate text-sm font-semibold text-slate-800">
              {user?.username}
            </div>
            <div
              className={`mt-0.5 inline-flex items-center gap-1 rounded-full px-2 py-px text-[11px] font-medium ${
                isAdmin
                  ? 'bg-amber-100/80 text-amber-600'
                  : 'bg-indigo-100/80 text-indigo-600'
              }`}
            >
              {isAdmin ? <CrownOutlined /> : <UserOutlined />}
              {isAdmin ? '管理员' : '访客'}
            </div>
          </div>
        </div>
      )}
      <Select
        className="w-full"
        size="small"
        value={currentToken}
        onChange={switchToken}
        options={USER_ACCOUNTS.map((a) => ({
          value: a.token,
          label: a.label,
        }))}
      />
    </div>
  )
}

export default UserSwitcher
