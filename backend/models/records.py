"""Row helpers. The public shapes live in shared.types."""

from datetime import datetime, timezone
from uuid import uuid4


def new_id() -> str:
    return uuid4().hex


def now() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()
