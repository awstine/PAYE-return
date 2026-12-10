import re

KRA_PIN_PATTERN = re.compile(r"^[AP][0-9]{9}[A-Z]$")
MONTH_PATTERN = re.compile(r"^\d{4}-(0[1-9]|1[0-2])$")
VALID_STATUSES = {"DRAFT", "SUBMITTED"}


def validate_full_name(value: str | None) -> str:
    if value is None or not isinstance(value, str) or not value.strip():
        raise ValueError("Full name is required.")
    cleaned = value.strip()
    if len(cleaned) < 2:
        raise ValueError("Full name must be at least 2 characters.")
    if len(cleaned) > 120:
        raise ValueError("Full name must be 120 characters or fewer.")
    return cleaned


def validate_kra_pin(value: str | None) -> str:
    if value is None or not isinstance(value, str) or not value.strip():
        raise ValueError("KRA PIN is required.")
    cleaned = value.strip()
    if not KRA_PIN_PATTERN.match(cleaned):
        raise ValueError(
            "KRA PIN must start with A or P, followed by 9 digits and 1 capital letter (e.g. A123456789B)."
        )
    return cleaned


def validate_month(value: str | None) -> str:
    if value is None or not isinstance(value, str) or not value.strip():
        raise ValueError("Return month is required.")
    cleaned = value.strip()
    if not MONTH_PATTERN.match(cleaned):
        raise ValueError("Month must use YYYY-MM format (e.g. 2026-12).")
    return cleaned


def validate_status_filter(value: str) -> str:
    normalized = value.strip().upper()
    if normalized not in VALID_STATUSES:
        raise ValueError("Status filter must be DRAFT or SUBMITTED.")
    return normalized
