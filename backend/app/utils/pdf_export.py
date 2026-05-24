import os
from datetime import datetime
from io import BytesIO
from typing import List, Optional

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import Flowable, PageBreak, Paragraph, SimpleDocTemplate, Spacer

from app.utils.html_plain import html_to_plain
from app.utils.html_to_pdf_flowables import html_to_pdf_flowables

DIFFICULTY_LABELS = ["", "简单", "较易", "中等", "较难", "困难"]

# 作答区尺寸（厘米）：按题型区分，选择题/填空题留白小，解答/函数/几何留白大
WORKSPACE_SMALL_CM = 2.5
WORKSPACE_LARGE_CM = 10.0
WORKSPACE_DEFAULT_CM = 5.0
GAP_SMALL_CM = 0.5
GAP_LARGE_CM = 1.2
GAP_DEFAULT_CM = 0.8

# 题型名称匹配（支持「函数与图像」「几何证明」等）
_SMALL_TYPE_KEYWORDS = ("选择题", "填空题")
_LARGE_TYPE_KEYWORDS = ("解答题", "函数", "几何", "证明")

_FONT_REGISTERED = False


def _register_chinese_font() -> str:
    global _FONT_REGISTERED
    font_name = "ExportCN"
    if _FONT_REGISTERED:
        return font_name

    candidates = [
        os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts", "msyh.ttc"),
        os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts", "msyhbd.ttc"),
        os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts", "simhei.ttf"),
        os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts", "simsun.ttc"),
        "/usr/share/fonts/truetype/wqy/wqy-microhei.ttc",
        "/System/Library/Fonts/PingFang.ttc",
    ]
    for path in candidates:
        if os.path.isfile(path):
            try:
                pdfmetrics.registerFont(TTFont(font_name, path))
                _FONT_REGISTERED = True
                return font_name
            except Exception:
                continue

    _FONT_REGISTERED = True
    return "Helvetica"


class ExportQuestionItem:
    def __init__(
        self,
        question_id: int,
        title: str,
        answer: Optional[str],
        analysis: Optional[str],
        subject_name: Optional[str],
        question_type_name: Optional[str],
        difficulty: int,
    ):
        self.question_id = question_id
        self.title = title
        self.answer = answer
        self.analysis = analysis
        self.subject_name = subject_name
        self.question_type_name = question_type_name
        self.difficulty = difficulty


def _workspace_category(question_type_name: Optional[str]) -> str:
    """返回 small | large | default"""
    if not question_type_name:
        return "default"
    name = question_type_name.strip()
    for kw in _SMALL_TYPE_KEYWORDS:
        if kw in name:
            return "small"
    for kw in _LARGE_TYPE_KEYWORDS:
        if kw in name:
            return "large"
    return "default"


def _workspace_height_for_type(question_type_name: Optional[str]) -> float:
    category = _workspace_category(question_type_name)
    if category == "small":
        return WORKSPACE_SMALL_CM * cm
    if category == "large":
        return WORKSPACE_LARGE_CM * cm
    return WORKSPACE_DEFAULT_CM * cm


def _gap_after_workspace_for_type(question_type_name: Optional[str]) -> float:
    category = _workspace_category(question_type_name)
    if category == "small":
        return GAP_SMALL_CM * cm
    if category == "large":
        return GAP_LARGE_CM * cm
    return GAP_DEFAULT_CM * cm


class AnswerWorkspace(Flowable):
    """固定高度的作答区（Flowable 保证版面高度不被压缩）"""

    def __init__(self, width: float, height: float, font_name: str):
        super().__init__()
        self.width = width
        self.height = height
        self.font_name = font_name

    def wrap(self, availWidth, availHeight):
        self.width = min(self.width, availWidth)
        return self.width, self.height

    def draw(self):
        canvas = self.canv
        canvas.saveState()
        canvas.setStrokeColor(colors.HexColor("#94a3b8"))
        canvas.setFillColor(colors.HexColor("#f1f5f9"))
        canvas.setLineWidth(0.8)
        canvas.rect(0, 0, self.width, self.height, stroke=1, fill=1)
        canvas.setFillColor(colors.HexColor("#64748b"))
        canvas.setFont(self.font_name, 9)
        canvas.drawString(10, self.height - 14, "作答区")
        canvas.restoreState()


def build_wrong_questions_pdf(
    questions: List[ExportQuestionItem],
    *,
    username: str,
    subject_name: str,
    type_label: str,
    source_label: str,
) -> bytes:
    font = _register_chinese_font()
    buffer = BytesIO()
    doc = SimpleDocTemplate(
        buffer,
        pagesize=A4,
        leftMargin=2 * cm,
        rightMargin=2 * cm,
        topMargin=2 * cm,
        bottomMargin=2 * cm,
        title="错题导出",
    )
    usable_width = A4[0] - doc.leftMargin - doc.rightMargin

    styles = getSampleStyleSheet()
    title_style = ParagraphStyle(
        "CNTitle",
        parent=styles["Title"],
        fontName=font,
        fontSize=18,
        alignment=TA_CENTER,
        spaceAfter=12,
    )
    h2_style = ParagraphStyle(
        "CNH2",
        parent=styles["Heading2"],
        fontName=font,
        fontSize=14,
        textColor=colors.HexColor("#1e40af"),
        spaceBefore=16,
        spaceAfter=10,
    )
    body_style = ParagraphStyle(
        "CNBody",
        parent=styles["Normal"],
        fontName=font,
        fontSize=11,
        leading=16,
        alignment=TA_LEFT,
    )
    meta_style = ParagraphStyle(
        "CNMeta",
        parent=styles["Normal"],
        fontName=font,
        fontSize=10,
        textColor=colors.grey,
        spaceAfter=6,
    )
    q_title_style = ParagraphStyle(
        "QN",
        parent=body_style,
        fontSize=12,
        textColor=colors.HexColor("#0f172a"),
        spaceBefore=4,
        spaceAfter=4,
    )
    q_title_follow_style = ParagraphStyle(
        "QNFollow",
        parent=q_title_style,
        spaceBefore=14,
    )

    story = []
    story.append(Paragraph("错题练习卷", title_style))
    story.append(
        Paragraph(
            f"导出用户：{username} &nbsp;|&nbsp; 科目：{subject_name} &nbsp;|&nbsp; "
            f"题型：{type_label} &nbsp;|&nbsp; 来源：{source_label}",
            meta_style,
        )
    )
    story.append(
        Paragraph(
            f"题目数量：{len(questions)} &nbsp;|&nbsp; 导出时间：{datetime.now().strftime('%Y-%m-%d %H:%M')}",
            meta_style,
        )
    )
    story.append(Spacer(1, 0.5 * cm))

    story.append(Paragraph("一、题目部分（请先独立完成）", h2_style))
    if not questions:
        story.append(Paragraph("（无符合条件的题目）", body_style))
    else:
        for i, q in enumerate(questions, 1):
            meta = f"第{i}题"
            if q.question_type_name:
                meta += f" · {q.question_type_name}"
            diff = DIFFICULTY_LABELS[q.difficulty] if 0 < q.difficulty < len(DIFFICULTY_LABELS) else ""
            if diff:
                meta += f" · {diff}"
            title_style = q_title_style if i == 1 else q_title_follow_style
            story.append(Paragraph(_escape(meta), title_style))
            title_parts = html_to_pdf_flowables(q.title, body_style, usable_width)
            if title_parts:
                story.extend(title_parts)
            else:
                story.append(Paragraph("（无题干）", body_style))
            story.append(Spacer(1, 0.3 * cm))
            workspace_h = _workspace_height_for_type(q.question_type_name)
            story.append(AnswerWorkspace(usable_width, workspace_h, font))
            story.append(Spacer(1, _gap_after_workspace_for_type(q.question_type_name)))

    story.append(PageBreak())
    story.append(Paragraph("二、答案与解析（统附于文末）", h2_style))

    for i, q in enumerate(questions, 1):
        story.append(Paragraph(_escape(f"第{i}题"), q_title_style))
        story.append(Paragraph(_escape("【答案】"), body_style))
        ans_parts = html_to_pdf_flowables(q.answer, body_style, usable_width)
        if ans_parts:
            story.extend(ans_parts)
        else:
            story.append(Paragraph(_escape("（暂无答案）"), body_style))
        if q.analysis:
            story.append(Paragraph(_escape("【解析】"), body_style))
            story.extend(html_to_pdf_flowables(q.analysis, body_style, usable_width))
        story.append(Spacer(1, 0.35 * cm))

    doc.build(story)
    return buffer.getvalue()


def _escape(text: str) -> str:
    return (
        text.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace("\n", "<br/>")
    )
