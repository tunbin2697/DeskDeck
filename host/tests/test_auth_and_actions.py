from __future__ import annotations

from pathlib import Path

import pytest

from host.adapters.windows_executor import _parse_safe_hotkey
from host.features.auth.handler import AuthService


def test_trusted_devices_hash_storage_rotation_and_revocation(tmp_path: Path) -> None:
    store = tmp_path / ".trusted_devices.json"
    auth = AuthService(
        legacy_token="legacy-ext-token",
        initial_pin="112233",
        storage_path=store,
        pin_ttl_seconds=300,
        rotate_pin_on_pair=True,
    )

    assert auth.get_pin_info()["pin"] == "112233"
    assert auth.verify_pin_and_issue_device("000000", "BadPhone") is None

    issued = auth.verify_pin_and_issue_device("112233", "OPPO CPH2743", client_ip="192.168.1.50")
    assert issued is not None
    raw_token, dev = issued

    # Token is verified, plaintext is NEVER written to disk
    assert auth.verify_bearer_token(raw_token, "192.168.1.50") is True
    assert raw_token not in store.read_text(encoding="utf-8")

    # PIN automatically rotated after successful pair
    assert auth.get_pin_info()["pin"] != "112233"

    # Reload from disk preserves trusted device
    auth2 = AuthService(
        legacy_token="legacy-ext-token",
        storage_path=store,
    )
    assert auth2.verify_bearer_token(raw_token) is True
    assert len(auth2.list_trusted_devices()) == 1

    # Revoke immediately blocks token
    assert auth2.revoke_device(dev.device_id) is True
    assert auth2.verify_bearer_token(raw_token) is False


def test_parse_safe_hotkey_accepts_valid_and_rejects_unknown() -> None:
    assert _parse_safe_hotkey("Ctrl+Shift+M") == (0x11, 0x10, ord("m"))
    assert _parse_safe_hotkey("Alt+F4") == (0x12, 0x73)
    with pytest.raises(ValueError):
        _parse_safe_hotkey("Ctrl+UnknownKey")
    with pytest.raises(ValueError):
        _parse_safe_hotkey("")
