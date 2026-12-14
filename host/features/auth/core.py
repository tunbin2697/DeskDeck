from __future__ import annotations

import hashlib
import hmac
import secrets


def hash_token(token: str) -> str:
    """One-way SHA-256 hex digest for storing device tokens safely at rest."""
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def verify_token_hash(candidate_token: str, stored_hash: str) -> bool:
    if not candidate_token or not stored_hash:
        return False
    return hmac.compare_digest(hash_token(candidate_token), stored_hash)


def generate_rotating_pin() -> str:
    return f"{secrets.randbelow(1_000_000):06d}"


def generate_device_token() -> str:
    return secrets.token_urlsafe(32)


def generate_device_id() -> str:
    return f"dev_{secrets.token_hex(6)}"
