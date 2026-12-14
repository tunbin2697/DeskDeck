from __future__ import annotations

import re
from pathlib import Path
from typing import Optional

_VALID_NAME_RE = re.compile(r"^[a-zA-Z0-9_-]+$")


class LocalIconProvider:
    """Serves allowlisted WebP icon stickers from host/assets/icons."""

    def __init__(self, icons_dir: Path) -> None:
        self._icons_dir = icons_dir.resolve()

    def list_icons(self) -> list[str]:
        if not self._icons_dir.exists():
            return []
        return sorted(
            p.stem
            for p in self._icons_dir.iterdir()
            if p.is_file() and p.suffix.lower() == ".webp" and _VALID_NAME_RE.match(p.stem)
        )

    def get_icon_bytes(self, name: str) -> Optional[bytes]:
        if not _VALID_NAME_RE.match(name):
            return None
        candidate = (self._icons_dir / f"{name}.webp").resolve()
        if not candidate.is_relative_to(self._icons_dir):
            return None
        if not candidate.exists() or not candidate.is_file():
            return None
        return candidate.read_bytes()
