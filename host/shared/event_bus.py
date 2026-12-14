from __future__ import annotations

import asyncio
import inspect
from collections import defaultdict
from dataclasses import dataclass
from typing import Any, Awaitable, Callable, TypeVar

TEvent = TypeVar("TEvent")
EventHandler = Callable[[Any], Any] | Callable[[Any], Awaitable[Any]]


@dataclass(frozen=True)
class WallpaperChangedEvent:
    source: str
    source_label: str
    etag: str
    force_ai_refresh: bool = True


@dataclass(frozen=True)
class ThemeUpdatedEvent:
    spec: dict[str, Any]
    origin: str  # "gemini" | "local" | "manual"


@dataclass(frozen=True)
class DeckUpdatedEvent:
    deck_state: dict[str, Any]
    origin: str  # "mobile" | "studio"


@dataclass(frozen=True)
class HostSyncRequestedEvent:
    origin: str


class EventBus:
    """In-process typed pub-sub event bus for decoupled cross-slice reactions."""

    def __init__(self) -> None:
        self._subscribers: dict[type[Any], list[EventHandler]] = defaultdict(list)

    def subscribe(self, event_type: type[TEvent], handler: Callable[[TEvent], Any]) -> None:
        if handler not in self._subscribers[event_type]:
            self._subscribers[event_type].append(handler)

    async def publish(self, event: Any) -> None:
        handlers = list(self._subscribers.get(type(event), ()))
        for handler in handlers:
            result = handler(event)
            if inspect.isawaitable(result):
                await result
        await asyncio.sleep(0)
