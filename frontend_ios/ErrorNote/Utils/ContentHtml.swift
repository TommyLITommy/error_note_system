import Foundation

/**
 * HTML 与批量导入工具
 * 对应 Web 端 utils/contentHtml.ts
 */

private let htmlTagRegex = try! NSRegularExpression(pattern: "<[a-z][\\s\\S]*>", options: .caseInsensitive)

/// 判断字符串是否包含 HTML 标签
func isHtmlContent(_ text: String) -> Bool {
    let range = NSRange(text.startIndex..., in: text)
    return htmlTagRegex.firstMatch(in: text, options: [], range: range) != nil
}

/// 去除 HTML 后截取预览
func plainTextPreview(_ text: String, maxLen: Int = 120) -> String {
    var stripped = text
        .replacingOccurrences(of: "<img[^>]*>", with: "[图片]", options: .regularExpression)
        .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    if stripped.count > maxLen {
        stripped = String(stripped.prefix(maxLen)) + "…"
    }
    return stripped
}

/// 判断内容是否有效
func hasContent(_ html: String?) -> Bool {
    guard let html, !html.isEmpty else { return false }
    if html.range(of: "<img\\s", options: .regularExpression) != nil { return true }
    return !html.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
}

/// 格式化计时 MM:SS
func formatElapsed(_ seconds: Int) -> String {
    String(format: "%02d:%02d", seconds / 60, seconds % 60)
}

/// 包装 HTML 供 WKWebView 渲染
func wrapHtmlForWebView(_ content: String) -> String {
    let body = isHtmlContent(content) ? content : content.replacingOccurrences(of: "\n", with: "<br/>")
    return """
    <!DOCTYPE html><html><head>
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <style>body{font-family:-apple-system,sans-serif;font-size:16px;line-height:1.6;padding:8px;margin:0}img{max-width:100%}</style>
    </head><body>\(body)</body></html>
    """
}

private let blockSepRegex = try! NSRegularExpression(pattern: "^-{3,}\\s*$", options: [.anchorsMatchLines])

/// 解析批量文本（--- 分隔）
func parseBatchText(_ raw: String) -> [BatchQuestionDraft] {
    let nsRaw = raw as NSString
    var blocks: [String] = []
    var lastIndex = 0
    let fullRange = NSRange(location: 0, length: nsRaw.length)

    blockSepRegex.enumerateMatches(in: raw, options: [], range: fullRange) { match, _, _ in
        guard let match else { return }
        let block = nsRaw.substring(with: NSRange(location: lastIndex, length: match.range.location - lastIndex))
        blocks.append(block.trimmingCharacters(in: .whitespacesAndNewlines))
        lastIndex = match.range.location + match.range.length
    }
    blocks.append(nsRaw.substring(from: lastIndex).trimmingCharacters(in: .whitespacesAndNewlines))

    return blocks.compactMap { block in
        let item = parseOneBlock(block)
        return item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : item
    }
}

private func parseOneBlock(_ block: String) -> BatchQuestionDraft {
    var titleLines: [String] = []
    var answer = ""
    var analysis = ""
    var note = ""
    var mode = "title"

    for line in block.components(separatedBy: "\n") {
        if let m = line.range(of: "^【答案】\\s*(.*)$", options: .regularExpression) {
            mode = "answer"
            answer = String(line[m]).replacingOccurrences(of: "^【答案】\\s*", with: "", options: .regularExpression)
            continue
        }
        if let _ = line.range(of: "^【解析】", options: .regularExpression) {
            mode = "analysis"
            analysis = line.replacingOccurrences(of: "^【解析】\\s*", with: "", options: .regularExpression)
            continue
        }
        if let _ = line.range(of: "^【笔记】", options: .regularExpression) {
            mode = "note"
            note = line.replacingOccurrences(of: "^【笔记】\\s*", with: "", options: .regularExpression)
            continue
        }
        switch mode {
        case "title": titleLines.append(line)
        case "answer": answer += (answer.isEmpty ? "" : "\n") + line
        case "analysis": analysis += (analysis.isEmpty ? "" : "\n") + line
        default: note += (note.isEmpty ? "" : "\n") + line
        }
    }

    return BatchQuestionDraft(
        title: titleLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines),
        answer: answer.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
        analysis: analysis.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
        personal_note: note.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
    )
}

/// 解析 JSON 数组批量导入
func parseBatchJson(_ raw: String) throws -> [BatchQuestionDraft] {
    guard let data = raw.data(using: .utf8),
          let array = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
        throw NSError(domain: "Parse", code: 1, userInfo: [NSLocalizedDescriptionKey: "JSON 须为数组格式"])
    }
    return try array.enumerated().map { index, row in
        guard let title = row["title"] as? String, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NSError(domain: "Parse", code: 2, userInfo: [NSLocalizedDescriptionKey: "第 \(index + 1) 项题目不能为空"])
        }
        return BatchQuestionDraft(
            title: title,
            answer: row["answer"] as? String,
            analysis: row["analysis"] as? String,
            personal_note: row["personal_note"] as? String
        )
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
