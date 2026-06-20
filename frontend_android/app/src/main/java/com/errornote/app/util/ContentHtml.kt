package com.errornote.app.util

import com.errornote.app.data.model.BatchQuestionDraft

/**
 * HTML 与批量导入工具，对应 Web 端 utils/contentHtml.ts。
 */

private val HTML_TAG_RE = Regex("<[a-z][\\s\\S]*>", RegexOption.IGNORE_CASE)

/** 判断字符串是否包含 HTML 标签 */
fun isHtmlContent(text: String): Boolean = HTML_TAG_RE.containsMatchIn(text)

/** 去除 HTML 后截取预览文本 */
fun plainTextPreview(text: String, maxLen: Int = 120): String {
    if (text.isBlank()) return ""
    val stripped = text
        .replace(Regex("<img[^>]*>", RegexOption.IGNORE_CASE), "[图片]")
        .replace(Regex("<[^>]+>"), "")
        .replace(Regex("\\s+"), " ")
        .trim()
    return if (stripped.length > maxLen) "${stripped.take(maxLen)}…" else stripped
}

/** 判断内容是否有效（含图片或纯文本非空） */
fun hasContent(html: String?): Boolean {
    if (html.isNullOrBlank()) return false
    if (Regex("<img\\s", RegexOption.IGNORE_CASE).containsMatchIn(html)) return true
    return html.replace(Regex("<[^>]+>"), "").trim().isNotEmpty()
}

private val IMG_BLOCK_RE = Regex("<p>\\s*<img[^>]*>\\s*</p>", RegexOption.IGNORE_CASE)
private val IMG_TAG_RE = Regex("<img[^>]*>", RegexOption.IGNORE_CASE)

/** 提取字段中的图片 HTML 块，供与纯文本合并存储 */
fun extractImageHtmlBlocks(html: String): String {
    val blocks = IMG_BLOCK_RE.findAll(html).joinToString("") { it.value }
    if (blocks.isNotEmpty()) return blocks
    return IMG_TAG_RE.findAll(html).joinToString("") { "<p>${it.value}</p>" }
}

/** 提取可编辑的纯文本（去掉图片与 HTML 标签） */
fun extractEditablePlainText(html: String): String =
    html.replace(IMG_BLOCK_RE, "")
        .replace(IMG_TAG_RE, "")
        .replace(Regex("<[^>]+>"), "")
        .trim()

/** 合并用户输入的文字与已有图片 HTML */
fun mergePlainTextAndImages(plain: String, imageBlocks: String): String {
    val text = plain.trim()
    val images = imageBlocks.trim()
    return when {
        text.isNotEmpty() && images.isNotEmpty() -> "$text$images"
        text.isNotEmpty() -> text
        else -> images
    }
}

private val BLOCK_SEP = Regex("^-{3,}\\s*$", RegexOption.MULTILINE)

/**
 * 解析批量文本：用 --- 分隔多题，支持【答案】【解析】【笔记】标记。
 */
fun parseBatchText(raw: String): List<BatchQuestionDraft> {
    return raw.split(BLOCK_SEP)
        .map { it.trim() }
        .filter { it.isNotEmpty() }
        .map { parseOneBlock(it) }
        .filter { it.title.isNotBlank() }
}

private fun parseOneBlock(block: String): BatchQuestionDraft {
    val lines = block.split("\n")
    val titleLines = mutableListOf<String>()
    var answer = ""
    var analysis = ""
    var personalNote = ""
    var mode = "title"

    for (line in lines) {
        val answerMatch = Regex("^【答案】\\s*(.*)$").find(line)
        val analysisMatch = Regex("^【解析】\\s*(.*)$").find(line)
        val noteMatch = Regex("^【笔记】\\s*(.*)$").find(line)

        when {
            answerMatch != null -> {
                mode = "answer"
                answer = answerMatch.groupValues[1]
            }
            analysisMatch != null -> {
                mode = "analysis"
                analysis = analysisMatch.groupValues[1]
            }
            noteMatch != null -> {
                mode = "note"
                personalNote = noteMatch.groupValues[1]
            }
            mode == "title" -> titleLines.add(line)
            mode == "answer" -> answer += if (answer.isEmpty()) line else "\n$line"
            mode == "analysis" -> analysis += if (analysis.isEmpty()) line else "\n$line"
            else -> personalNote += if (personalNote.isEmpty()) line else "\n$line"
        }
    }

    return BatchQuestionDraft(
        title = titleLines.joinToString("\n").trim(),
        answer = answer.trim().ifEmpty { null },
        analysis = analysis.trim().ifEmpty { null },
        personal_note = personalNote.trim().ifEmpty { null }
    )
}

/** 解析 JSON 数组格式的批量题目 */
fun parseBatchJson(raw: String): List<BatchQuestionDraft> {
    val gson = com.google.gson.Gson()
    val type = object : com.google.gson.reflect.TypeToken<List<Map<String, Any?>>>() {}.type
    val data: List<Map<String, Any?>> = gson.fromJson(raw, type)
        ?: throw IllegalArgumentException("JSON 须为数组格式")

    return data.mapIndexed { index, row ->
        val title = row["title"]?.toString()?.trim()
            ?: throw IllegalArgumentException("第 ${index + 1} 项缺少 title 字段")
        if (title.isEmpty()) throw IllegalArgumentException("第 ${index + 1} 项题目不能为空")
        BatchQuestionDraft(
            title = title,
            answer = row["answer"]?.toString(),
            analysis = row["analysis"]?.toString(),
            personal_note = row["personal_note"]?.toString()
        )
    }
}

/** 格式化计时器显示 MM:SS，对应 useQuestionTimer.ts */
fun formatElapsed(seconds: Int): String {
    val m = seconds / 60
    val s = seconds % 60
    return "%02d:%02d".format(m, s)
}

/** 包装 HTML 为完整页面供 WebView 渲染 */
fun wrapHtmlForWebView(content: String): String {
    val body = if (isHtmlContent(content)) content else content.replace("\n", "<br/>")
    return """
        <!DOCTYPE html>
        <html><head>
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <style>
          body { font-family: sans-serif; font-size: 16px; line-height: 1.6; padding: 8px; margin: 0; }
          img { max-width: 100%; height: auto; }
        </style>
        </head><body>$body</body></html>
    """.trimIndent()
}
