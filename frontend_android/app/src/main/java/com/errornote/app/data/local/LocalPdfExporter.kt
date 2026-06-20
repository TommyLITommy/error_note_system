package com.errornote.app.data.local

import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.pdf.PdfDocument
import java.io.File
import java.io.FileOutputStream

/** 离线 PDF 导出：题目在前，答案与解析在后 */
object LocalPdfExporter {

    private const val PAGE_WIDTH = 595
    private const val PAGE_HEIGHT = 842
    private const val MARGIN = 48f
    private const val LINE_HEIGHT = 18f

    fun export(subjectName: String, items: List<ExportItem>, outputFile: File) {
        if (items.isEmpty()) throw IllegalArgumentException("没有可导出的错题")
        val document = PdfDocument()
        var pageNumber = 1

        fun newPage(): Pair<PdfDocument.Page, Canvas> {
            val pageInfo = PdfDocument.PageInfo.Builder(PAGE_WIDTH, PAGE_HEIGHT, pageNumber++).create()
            val page = document.startPage(pageInfo)
            return page to page.canvas
        }

        val titlePaint = Paint().apply { textSize = 16f; isFakeBoldText = true }
        val bodyPaint = Paint().apply { textSize = 12f }
        val labelPaint = Paint().apply { textSize = 12f; isFakeBoldText = true }

        var (page, canvas) = newPage()
        var y = MARGIN
        canvas.drawText("错题导出 - $subjectName", MARGIN, y, titlePaint)
        y += LINE_HEIGHT * 2
        canvas.drawText("第一部分：题目（共 ${items.size} 题）", MARGIN, y, labelPaint)
        y += LINE_HEIGHT * 1.5f

        items.forEachIndexed { index, item ->
            val header = "${index + 1}. [${item.typeName ?: "题型"}] ${stripHtml(item.title)}"
            val lines = wrapText(header, bodyPaint, PAGE_WIDTH - MARGIN * 2)
            lines.forEach { line ->
                if (y > PAGE_HEIGHT - MARGIN) {
                    document.finishPage(page)
                    val next = newPage()
                    page = next.first
                    canvas = next.second
                    y = MARGIN
                }
                canvas.drawText(line, MARGIN, y, bodyPaint)
                y += LINE_HEIGHT
            }
            y += LINE_HEIGHT * 0.5f
        }

        document.finishPage(page)
        var (answerPage, answerCanvas) = newPage()
        y = MARGIN
        answerCanvas.drawText("第二部分：答案与解析", MARGIN, y, labelPaint)
        y += LINE_HEIGHT * 1.5f

        items.forEachIndexed { index, item ->
            val blocks = listOf(
                "${index + 1}. 答案：${stripHtml(item.answer ?: "（无）")}",
                "   解析：${stripHtml(item.analysis ?: "（无）")}"
            )
            blocks.forEach { block ->
                wrapText(block, bodyPaint, PAGE_WIDTH - MARGIN * 2).forEach { line ->
                    if (y > PAGE_HEIGHT - MARGIN) {
                        document.finishPage(answerPage)
                        val next = newPage()
                        answerPage = next.first
                        answerCanvas = next.second
                        y = MARGIN
                    }
                    answerCanvas.drawText(line, MARGIN, y, bodyPaint)
                    y += LINE_HEIGHT
                }
            }
            y += LINE_HEIGHT * 0.5f
        }
        document.finishPage(answerPage)

        FileOutputStream(outputFile).use { document.writeTo(it) }
        document.close()
    }

    private fun stripHtml(text: String): String =
        text.replace(Regex("<[^>]+>"), "").replace("&nbsp;", " ").trim()

    private fun wrapText(text: String, paint: Paint, maxWidth: Float): List<String> {
        if (text.isEmpty()) return listOf("")
        val result = mutableListOf<String>()
        var line = StringBuilder()
        text.forEach { ch ->
            val candidate = line.toString() + ch
            if (paint.measureText(candidate) > maxWidth && line.isNotEmpty()) {
                result.add(line.toString())
                line = StringBuilder().append(ch)
            } else {
                line.append(ch)
            }
        }
        if (line.isNotEmpty()) result.add(line.toString())
        return result
    }
}
