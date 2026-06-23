import UIKit

/// 离线 PDF 导出，对应 Android LocalPdfExporter
enum LocalPdfExporter {
    private static let pageWidth: CGFloat = 595
    private static let pageHeight: CGFloat = 842
    private static let margin: CGFloat = 48
    private static let lineHeight: CGFloat = 18

    static func export(subjectName: String, items: [ExportItem]) throws -> Data {
        guard !items.isEmpty else { throw ApiError(message: "没有可导出的错题") }

        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight))
        return renderer.pdfData { ctx in
            var y = margin
            func newPage() {
                ctx.beginPage()
                y = margin
            }
            newPage()

            draw("错题导出 - \(subjectName)", x: margin, y: &y, bold: true, size: 16, ctx: ctx)
            y += lineHeight
            draw("第一部分：题目（共 \(items.count) 题）", x: margin, y: &y, bold: true, size: 12, ctx: ctx)
            y += lineHeight * 0.5

            for (i, item) in items.enumerated() {
                let header = "\(i + 1). [\(item.typeName ?? "题型")] \(stripHtml(item.title))"
                for line in wrap(header, maxWidth: pageWidth - margin * 2) {
                    ensureSpace(&y, ctx: ctx, newPage: newPage)
                    draw(line, x: margin, y: &y, bold: false, size: 12, ctx: ctx)
                }
                y += lineHeight * 0.3
            }

            newPage()
            draw("第二部分：答案与解析", x: margin, y: &y, bold: true, size: 12, ctx: ctx)
            y += lineHeight * 0.5

            for (i, item) in items.enumerated() {
                let blocks = [
                    "\(i + 1). 答案：\(stripHtml(item.answer ?? "（无）"))",
                    "   解析：\(stripHtml(item.analysis ?? "（无）"))"
                ]
                for block in blocks {
                    for line in wrap(block, maxWidth: pageWidth - margin * 2) {
                        ensureSpace(&y, ctx: ctx, newPage: newPage)
                        draw(line, x: margin, y: &y, bold: false, size: 12, ctx: ctx)
                    }
                }
                y += lineHeight * 0.3
            }
        }
    }

    private static func ensureSpace(_ y: inout CGFloat, ctx: UIGraphicsPDFRendererContext, newPage: () -> Void) {
        if y > pageHeight - margin {
            newPage()
        }
    }

    private static func draw(_ text: String, x: CGFloat, y: inout CGFloat, bold: Bool, size: CGFloat, ctx: UIGraphicsPDFRendererContext) {
        let font = bold ? UIFont.boldSystemFont(ofSize: size) : UIFont.systemFont(ofSize: size)
        let attrs: [NSAttributedString.Key: Any] = [.font: font]
        (text as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: attrs)
        y += lineHeight
    }

    private static func stripHtml(_ text: String) -> String {
        text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func wrap(_ text: String, maxWidth: CGFloat) -> [String] {
        guard !text.isEmpty else { return [""] }
        let font = UIFont.systemFont(ofSize: 12)
        var lines: [String] = []
        var line = ""
        for ch in text {
            let candidate = line + String(ch)
            let w = (candidate as NSString).size(withAttributes: [.font: font]).width
            if w > maxWidth && !line.isEmpty {
                lines.append(line)
                line = String(ch)
            } else {
                line = candidate
            }
        }
        if !line.isEmpty { lines.append(line) }
        return lines
    }
}
