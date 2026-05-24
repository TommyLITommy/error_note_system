import React, { createContext, useCallback, useContext, useEffect, useState } from 'react'
import { getMe } from '../api/auth'
import { AUTH_TOKEN_KEY, DEFAULT_TOKEN } from '../constants/users'
import { CurrentUser, isAdmin } from '../types/auth'
import { setAuthToken } from '../utils/request'

interface AuthContextValue {
  user: CurrentUser | null
  loading: boolean
  isAdmin: boolean
  /** 每次切换 Token 递增，用于刷新侧栏计数与列表 */
  sessionKey: number
  switchToken: (token: string) => void
  refreshUser: () => Promise<void>
}

const AuthContext = createContext<AuthContextValue | null>(null)

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [user, setUser] = useState<CurrentUser | null>(null)
  const [loading, setLoading] = useState(true)
  const [sessionKey, setSessionKey] = useState(0)

  const refreshUser = useCallback(async () => {
    try {
      const res = await getMe()
      if (res.code === 200 && res.data?.user) {
        setUser(res.data.user)
      } else {
        setUser(null)
      }
    } catch {
      setUser(null)
    }
  }, [])

  const switchToken = useCallback(
    (token: string) => {
      localStorage.setItem(AUTH_TOKEN_KEY, token)
      setAuthToken(token)
      setSessionKey((k) => k + 1)
      setLoading(true)
      refreshUser().finally(() => setLoading(false))
    },
    [refreshUser]
  )

  useEffect(() => {
    const saved = localStorage.getItem(AUTH_TOKEN_KEY) || DEFAULT_TOKEN
    setAuthToken(saved)
    refreshUser().finally(() => setLoading(false))
  }, [refreshUser])

  return (
    <AuthContext.Provider
      value={{
        user,
        loading,
        isAdmin: isAdmin(user),
        sessionKey,
        switchToken,
        refreshUser,
      }}
    >
      {children}
    </AuthContext.Provider>
  )
}

export function useAuth() {
  const ctx = useContext(AuthContext)
  if (!ctx) {
    throw new Error('useAuth must be used within AuthProvider')
  }
  return ctx
}
