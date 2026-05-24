import request from '../utils/request'
import { ApiResponse } from '../types'
import { CurrentUser } from '../types/auth'

export const getMe = (): Promise<ApiResponse<{ user: CurrentUser }>> => {
  return request.get('/auth/me')
}
