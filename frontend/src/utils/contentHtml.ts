export interface BatchQuestionDraft {
  title: string
  answer?: string
  analysis?: string
  personal_note?: string
}

const HTML_TAG_RE = /<[a-z][\s\S]*>/i

export function isHtmlContent(text: string): boolean {
  return HTML_TAG_RE.test(text)
}

export function plainTextPreview(text: string, maxLen = 120): string {
  if (!text) return ''
  const stripped = text
    .replace(/<img[^>]*>/gi, '[图片]')
    .replace(/<[^>]+>/g, '')
    .replace(/\s+/g, ' ')
    .trim()
  return stripped.length > maxLen ? `${stripped.slice(0, maxLen)}…` : stripped
}

const BLOCK_SEP = /^-{3,}\s*$/m

export function parseBatchText(raw: string): BatchQuestionDraft[] {
  const blocks = raw
    .split(BLOCK_SEP)
    .map((b) => b.trim())
    .filter(Boolean)

  return blocks.map(parseOneBlock).filter((item) => item.title.trim())
}

function parseOneBlock(block: string): BatchQuestionDraft {
  const lines = block.split('\n')
  const titleLines: string[] = []
  let answer = ''
  let analysis = ''
  let personal_note = ''
  let mode: 'title' | 'answer' | 'analysis' | 'note' = 'title'

  for (const line of lines) {
    const answerMatch = line.match(/^【答案】\s*(.*)$/)
    const analysisMatch = line.match(/^【解析】\s*(.*)$/)
    const noteMatch = line.match(/^【笔记】\s*(.*)$/)

    if (answerMatch) {
      mode = 'answer'
      answer = answerMatch[1]
      continue
    }
    if (analysisMatch) {
      mode = 'analysis'
      analysis = analysisMatch[1]
      continue
    }
    if (noteMatch) {
      mode = 'note'
      personal_note = noteMatch[1]
      continue
    }

    if (mode === 'title') titleLines.push(line)
    else if (mode === 'answer') answer += (answer ? '\n' : '') + line
    else if (mode === 'analysis') analysis += (analysis ? '\n' : '') + line
    else personal_note += (personal_note ? '\n' : '') + line
  }

  return {
    title: titleLines.join('\n').trim(),
    answer: answer.trim() || undefined,
    analysis: analysis.trim() || undefined,
    personal_note: personal_note.trim() || undefined,
  }
}

export function parseBatchJson(raw: string): BatchQuestionDraft[] {
  const data = JSON.parse(raw) as unknown
  if (!Array.isArray(data)) {
    throw new Error('JSON 须为数组格式')
  }
  return data.map((row, index) => {
    if (!row || typeof row !== 'object' || !('title' in row)) {
      throw new Error(`第 ${index + 1} 项缺少 title 字段`)
    }
    const item = row as Record<string, unknown>
    const title = String(item.title ?? '').trim()
    if (!title) throw new Error(`第 ${index + 1} 项题目不能为空`)
    return {
      title,
      answer: item.answer != null ? String(item.answer) : undefined,
      analysis: item.analysis != null ? String(item.analysis) : undefined,
      personal_note: item.personal_note != null ? String(item.personal_note) : undefined,
    }
  })
}
