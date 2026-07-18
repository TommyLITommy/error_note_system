/**
 * 认证 API，对应 frontend/src/api/auth.ts
 */
const { get } = require('../utils/request')

function getMe() {
  return get('auth/me')
}

module.exports = { getMe }
