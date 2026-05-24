import React from 'react'
import { Select, Tag, Spin } from 'antd'
import { UserOutlined, CrownOutlined } from '@ant-design/icons'
import { useAuth } from '../contexts/AuthContext'
import { AUTH_TOKEN_KEY, USER_ACCOUNTS } from '../constants/users'
import { getAuthToken } from '../utils/request'

const UserSwitcher: React.FC<{ collapsed?: boolean }> = ({ collapsed }) => {
  const { user, loading, switchToken } = useAuth()
  const currentToken = localStorage.getItem(AUTH_TOKEN_KEY) || getAuthToken()

  if (collapsed) {
    return (
      <div className="flex justify-center py-2">
        {user?.role === 'admin' ? (
          <CrownOutlined className="text-amber-500" title={user.username} />
        ) : (
          <UserOutlined className="text-blue-500" title={user?.username} />
        )}
      </div>
    )
  }

  return (
    <div className="px-3 py-3 border-b border-gray-200 bg-slate-50">
      <div className="text-xs text-gray-500 mb-1.5">当前账号</div>
      {loading ? (
        <Spin size="small" />
      ) : (
        <div className="flex items-center gap-2 mb-2">
          {user?.role === 'admin' ? (
            <Tag color="gold" icon={<CrownOutlined />}>
              管理员
            </Tag>
          ) : (
            <Tag color="blue" icon={<UserOutlined />}>
              访客
            </Tag>
          )}
          <span className="text-sm font-medium text-gray-700">{user?.username}</span>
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
