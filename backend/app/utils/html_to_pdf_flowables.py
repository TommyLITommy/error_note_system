"""
将富文本 HTML（含 base64 / 本地图片）转为 ReportLab Flowable 列表。
"""
import base64
import os
import re
from io import BytesIO
from typing import List, Optional
from urllib.parse import unquote

from PIL import Image as PILImage
from reportlab.lib.units import cm
from reportlab.platypus import Image as RLImage, Paragraph, Spacer
from reportlab.lib.styles import ParagraphStyle

from app.utils.html_plain import html_to_plain

# 匹配完整 <img ...> 标签（避免只吃掉 src 而把 alt/style 当正文输出）
_IMG_TAG_RE = re.compile(r"<img\b[^>]*/?>", re.I)
_IMG_SRC_IN_TAG_RE = re.compile(
    r"""src\s*=\s*(?:["']([^"']*)["']|([^\s>]+))""",
    re.I,
)

_BACKEND_ROOT = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "..")
)

_MAX_IMAGE_HEIGHT = 16 * cm


def _escape(text: str) -> str:
    return (
        text.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace("\n", "<br/>")
    )


def _decode_data_url(src: str) -> Optional[bytes]:
    if not src.lower().startswith("data:"):
        return None
    if "," not in src:
        return None
    try:
        return base64.b64decode(src.split(",", 1)[1], validate=False)
    except Exception:
        return None


def _resolve_file_path(src: str) -> Optional[str]:
    src = unquote(src.strip())
    if os.path.isfile(src):
        return src
    candidates = [
        os.path.join(_BACKEND_ROOT, src.lstrip("/\\")),
        os.path.join(_BACKEND_ROOT, "sample_images", os.path.basename(src)),
    ]
    for path in candidates:
        if os.path.isfile(path):
            return path
    return None


def _load_image_bytes(src: str) -> Optional[bytes]:
    data = _decode_data_url(src)
    if data:
        return data
    path = _resolve_file_path(src)
    if path:
        try:
            with open(path, "rb") as f:
                return f.read()
        except OSError:
            return None
    return None


def _make_rl_image(image_bytes: bytes, max_width: float) -> Optional[RLImage]:
    try:
        bio = BytesIO(image_bytes)
        pil = PILImage.open(bio)
        pil.load()
        if pil.mode in ("RGBA", "P", "LA"):
            background = PILImage.new("RGB", pil.size, (255, 255, 255))
            if pil.mode == "P":
                pil = pil.convert("RGBA")
            background.paste(pil, mask=pil.split()[-1] if pil.mode == "RGBA" else None)
            pil = background
        elif pil.mode != "RGB":
            pil = pil.convert("RGB")

        out = BytesIO()
        pil.save(out, format="JPEG", quality=88)
        out.seek(0)

        iw, ih = pil.size
        if iw <= 0 or ih <= 0:
            return None

        scale = min(max_width / iw, 1.0)
        w, h = iw * scale, ih * scale
        if h > _MAX_IMAGE_HEIGHT:
            scale2 = _MAX_IMAGE_HEIGHT / h
            w *= scale2
            h *= scale2

        return RLImage(out, width=w, height=h)
    except Exception:
        return None


def _text_segment_to_paragraph(segment: str, body_style: ParagraphStyle) -> Optional[Paragraph]:
    plain = html_to_plain(segment)
    if not plain:
        return None
    return Paragraph(_escape(plain), body_style)


def html_to_pdf_flowables(
    html_content: Optional[str],
    body_style: ParagraphStyle,
    max_width: float,
) -> List:
    """解析 HTML：文本转 Paragraph，图片嵌入 PDF。"""
    if not html_content or not html_content.strip():
        return []

    if not _IMG_TAG_RE.search(html_content):
        para = _text_segment_to_paragraph(html_content, body_style)
        return [para] if para else []

    flowables: List = []
    last_end = 0

    for match in _IMG_TAG_RE.finditer(html_content):
        before = html_content[last_end : match.start()]
        para = _text_segment_to_paragraph(before, body_style)
        if para:
            flowables.append(para)

        tag = match.group(0)
        src_match = _IMG_SRC_IN_TAG_RE.search(tag)
        src = None
        if src_match:
            src = src_match.group(1) or src_match.group(2)

        raw = _load_image_bytes(src) if src else None
        if raw:
            img = _make_rl_image(raw, max_width)
            if img:
                flowables.append(img)
                flowables.append(Spacer(1, 0.2 * cm))
            else:
                flowables.append(Paragraph(_escape("[图片无法嵌入]"), body_style))
        else:
            flowables.append(Paragraph(_escape("[图片]"), body_style))

        last_end = match.end()

    tail = html_content[last_end:]
    para = _text_segment_to_paragraph(tail, body_style)
    if para:
        flowables.append(para)

    return flowables
