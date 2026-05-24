export type UserRole = 'admin' | 'guest'

export interface CurrentUser {
  id: number
  username: string
  role: UserRole
}

export function isAdmin(user: CurrentUser | null): boolean {
  return user?.role === 'admin'
}
