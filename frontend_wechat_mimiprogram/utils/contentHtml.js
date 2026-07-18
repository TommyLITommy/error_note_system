/**
 * HTML / 批量导入工具，对应 Web 端 utils/contentHtml.ts
 */

function isHtmlContent(text) {
  return /<[a-z][\s\S]*>/i.test(text || '')
}

function plainTextPreview(text, maxLen = 120) {
  let stripped = String(text || '')
    .replace(/<img[^>]*>/gi, '[图片]')
    .replace(/<[^>]+>/g, '')
    .replace(/\s+/g, ' ')
    .trim()
  if (stripped.length > maxLen) stripped = `${stripped.slice(0, maxLen)}…`
  return stripped
}

function hasContent(html) {
  if (!html) return false
  if (/<img\s/i.test(html)) return true
  return html.replace(/<[^>]+>/g, '').trim().length > 0
}

function formatElapsed(seconds) {
  const m = Math.floor(seconds / 60)
  const s = seconds % 60
  return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`
}

/** 转成 rich-text nodes 可用的 HTML 片段 */
function toRichTextHtml(content) {
  if (!content) return ''
  if (isHtmlContent(content)) return content
  return content.replace(/\n/g, '<br/>')
}

function parseBatchText(raw) {
  const blocks = String(raw || '')
    .split(/^---+\s*$/m)
    .map((b) => b.trim())
    .filter(Boolean)

  return blocks
    .map((block) => {
      const titleLines = []
      let answer = ''
      let analysis = ''
      let note = ''
      let mode = 'title'

      block.split('\n').forEach((line) => {
        if (/^【答案】/.test(line)) {
          mode = 'answer'
          answer = line.replace(/^【答案】\s*/, '')
          return
        }
        if (/^【解析】/.test(line)) {
          mode = 'analysis'
          analysis = line.replace(/^【解析】\s*/, '')
          return
        }
        if (/^【笔记】/.test(line)) {
          mode = 'note'
          note = line.replace(/^【笔记】\s*/, '')
          return
        }
        if (mode === 'title') titleLines.push(line)
        else if (mode === 'answer') answer += (answer ? '\n' : '') + line
        else if (mode === 'analysis') analysis += (analysis ? '\n' : '') + line
        else note += (note ? '\n' : '') + line
      })

      const title = titleLines.join('\n').trim()
      return {
        title,
        answer: answer.trim() || undefined,
        analysis: analysis.trim() || undefined,
        personal_note: note.trim() || undefined,
      }
    })
    .filter((item) => item.title)
}

function parseBatchJson(raw) {
  const array = JSON.parse(raw)
  if (!Array.isArray(array)) throw new Error('JSON 须为数组格式')
  return array.map((row, index) => {
    if (!row || !String(row.title || '').trim()) {
      throw new Error(`第 ${index + 1} 项题目不能为空`)
    }
    return {
      title: row.title,
      answer: row.answer,
      analysis: row.analysis,
      personal_note: row.personal_note,
    }
  })
}

module.exports = {
  isHtmlContent,
  plainTextPreview,
  hasContent,
  formatElapsed,
  toRichTextHtml,
  parseBatchText,
  parseBatchJson,
}
