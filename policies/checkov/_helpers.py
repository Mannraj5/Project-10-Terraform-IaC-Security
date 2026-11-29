"""Small helpers shared by the custom checks."""

from __future__ import annotations

import json
from typing import Any

ALLOWED_REGION = "ap-southeast-2"


def first(conf: dict[str, Any], key: str) -> Any:
    """Checkov wraps every attribute in a list; return the inner value (or None)."""
    value = conf.get(key)
    if isinstance(value, list):
        return value[0] if value else None
    return value


def is_unresolved(value: Any) -> bool:
    """True for values Checkov could not evaluate, e.g. 'var.x' or '${...}'."""
    return isinstance(value, str) and (
        "${" in value or value.startswith(("var.", "local.", "module.", "data."))
    )


def as_policy(value: Any) -> dict[str, Any] | None:
    """Turn a policy attribute (dict, JSON string or Checkov list) into a dict."""
    if isinstance(value, list):
        value = value[0] if value else None
    if isinstance(value, dict):
        return value
    if isinstance(value, str):
        try:
            parsed = json.loads(value)
        except ValueError:
            return None
        return parsed if isinstance(parsed, dict) else None
    return None


def as_list(value: Any) -> list[Any]:
    if value is None:
        return []
    return value if isinstance(value, list) else [value]
