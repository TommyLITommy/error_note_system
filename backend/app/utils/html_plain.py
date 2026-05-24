import html
import re

_IMG_ALT_RE = re.compile(r'<img[^>]*alt=["\']([^"\']*)["\'][^>]*>', re.I)
_TAG_RE = re.compile(r"<[^>]+>")


def html_to_plain(text: str | None) -> str:
    if not text:
        return ""
    s = text
    s = _IMG_ALT_RE.sub(r"[图片:\1]", s)
    s = re.sub(r"<img[^>]*>", "[图片]", s, flags=re.I)
    s = re.sub(r"<br\s*/?>", "\n", s, flags=re.I)
    s = _TAG_RE.sub("", s)
    s = html.unescape(s)
    return s.strip()
