import axios from 'axios'
import { getAuthToken } from '../utils/request'

export interface ExportPdfParams {
  subject_id: number
  source: 'private' | 'public' | 'mixed'
  question_type_id?: number | null
  count: number
  shuffle?: boolean
}

async function parseBlobError(data: Blob): Promise<string> {
  const text = await data.text()
  try {
    const err = JSON.parse(text) as { message?: string; detail?: string | { msg?: string }[] }
    if (typeof err.detail === 'string') return err.detail
    if (Array.isArray(err.detail) && err.detail[0]?.msg) return err.detail[0].msg
    return err.message || text || '导出失败'
  } catch {
    return text || '导出失败'
  }
}

export async function downloadWrongQuestionsPdf(params: ExportPdfParams): Promise<void> {
  let response
  try {
    response = await axios.post('/questions/export/pdf', params, {
      baseURL: '/api',
      timeout: 120000,
      responseType: 'blob',
      headers: {
        Authorization: getAuthToken(),
        'Content-Type': 'application/json',
      },
    })
  } catch (error) {
    if (axios.isAxiosError(error) && error.response?.data instanceof Blob) {
      throw new Error(await parseBlobError(error.response.data))
    }
    throw error
  }

  const contentType = String(response.headers['content-type'] || '')
  if (!contentType.includes('application/pdf')) {
    const text = await (response.data as Blob).text()
    try {
      const err = JSON.parse(text) as { message?: string; detail?: string }
      throw new Error(err.message || err.detail || '导出失败')
    } catch (e) {
      if (e instanceof Error && e.message !== '导出失败') throw e
      throw new Error(text || '导出失败')
    }
  }

  const blob = new Blob([response.data], { type: 'application/pdf' })
  const disposition = response.headers['content-disposition'] as string | undefined
  let filename = '错题导出.pdf'
  if (disposition) {
    const match = disposition.match(/filename\*=UTF-8''(.+)/i)
    if (match) {
      filename = decodeURIComponent(match[1])
    }
  }

  const url = window.URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = filename
  document.body.appendChild(link)
  link.click()
  link.remove()
  window.URL.revokeObjectURL(url)
}
