from shared.contracts.errors import ContractError

MAX_NAME_LENGTH = 16
MAX_PLAYERS = 4
ENET_PORT = 7777


def clean_display_name(value: object, field: str = "name") -> str:
    if not isinstance(value, str):
        raise ContractError(f"{field} must be a string")
    clean = value.strip()[:MAX_NAME_LENGTH]
    if not clean:
        raise ContractError(f"{field} is required")
    return clean


def require_object(value: object, label: str = "body") -> dict:
    if not isinstance(value, dict):
        raise ContractError(f"{label} must be a JSON object")
    return value


def optional_dict(value: object, field: str) -> dict:
    if value is None:
        return {}
    if not isinstance(value, dict):
        raise ContractError(f"{field} must be an object")
    return value
