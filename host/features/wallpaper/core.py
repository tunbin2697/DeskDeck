from __future__ import annotations

import hashlib
import io
from datetime import datetime
from typing import Any

from PIL import Image


def compute_time_slot_key(interval_minutes: int, now: datetime | None = None) -> str:
    """Deterministic time-of-day slot key so wallpapers rotate on schedule, not on reopen."""
    dt = now or datetime.now()
    safe_interval = max(1, interval_minutes)
    slot = (dt.hour * 60 + dt.minute) // safe_interval
    return f"{dt.year:04d}{dt.month:02d}{dt.day:02d}_{slot}"


def pick_url_for_slot(urls: list[str], slot_key: str) -> str | None:
    if not urls:
        return None
    digest = hashlib.sha256(slot_key.encode("utf-8")).digest()
    idx = int.from_bytes(digest[:4], "big") % len(urls)
    return urls[idx]


def parse_bing_image_urls(payload: Any) -> list[str]:
    if not isinstance(payload, dict):
        return []
    images = payload.get("images")
    if not isinstance(images, list):
        return []
    urls: list[str] = []
    for item in images:
        if not isinstance(item, dict):
            continue
        rel = str(item.get("url", "")).strip()
        if rel.startswith("/"):
            urls.append(f"https://www.bing.com{rel}")
        elif rel.startswith(("http://", "https://")):
            urls.append(rel)
    return urls


def parse_wallhaven_image_urls(payload: Any, max_file_size: int = 8 * 1024 * 1024) -> list[str]:
    if not isinstance(payload, dict):
        return []
    items = payload.get("data")
    if not isinstance(items, list):
        return []
    urls: list[str] = []
    for item in items:
        if not isinstance(item, dict):
            continue
        path = str(item.get("path", "")).strip()
        file_size = item.get("file_size")
        thumbs = item.get("thumbs") if isinstance(item.get("thumbs"), dict) else {}
        large_thumb = str(thumbs.get("large") or thumbs.get("original") or "").strip()

        if isinstance(file_size, int) and file_size > max_file_size and large_thumb.startswith(("http://", "https://")):
            urls.append(large_thumb)
        elif path.startswith(("http://", "https://")):
            urls.append(path)
        elif large_thumb.startswith(("http://", "https://")):
            urls.append(large_thumb)
    return urls


def encode_image_to_webp(raw_bytes: bytes, max_width: int = 1024) -> tuple[bytes, str]:
    """Pure image resize + WebP conversion returning `(webp_bytes, short_etag)`."""
    with Image.open(io.BytesIO(raw_bytes)) as img:
        img.seek(0)
        rgb = img.convert("RGB")
        if rgb.width > max_width:
            new_h = max(1, round(rgb.height * (max_width / rgb.width)))
            rgb = rgb.resize((max_width, new_h), Image.Resampling.LANCZOS)
        buf = io.BytesIO()
        rgb.save(buf, format="WEBP", quality=82, method=4)
        webp = buf.getvalue()
    etag = hashlib.sha256(webp).hexdigest()[:16]
    return webp, etag
