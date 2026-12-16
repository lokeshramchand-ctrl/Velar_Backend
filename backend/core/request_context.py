import logging

from fastapi import Request
from limits import parse as parse_limit

from core.config import settings
from core.rate_limiter import limiter

logger = logging.getLogger(__name__)

security_logger = logging.getLogger("velar.security")
_SUSPICIOUS_IP_LIMIT = parse_limit(settings.SUSPICIOUS_IP_DENIAL_LIMIT)


def get_client_ip(request: Request) -> str:
    if request.client:
        return request.client.host

    return "unknown"


def get_user_agent(request: Request) -> str | None:
    return request.headers.get("user-agent")


def get_device_fingerprint(request: Request) -> str | None:
    try:
        components = [
            request.headers.get("user-agent", ""),
            request.headers.get("accept-language", ""),
            request.headers.get("accept-encoding", ""),
        ]
        fingerprint_str = "|".join(components)

        import hashlib
        return hashlib.sha256(fingerprint_str.encode()).hexdigest()[:16]
    except Exception as e:
        logger.warning(f"Failed to generate device fingerprint: {str(e)}")
        return None


class RequestContextData:

    def __init__(self, request: Request):
        self.ip_address = get_client_ip(request)
        self.user_agent = get_user_agent(request)
        self.device_fingerprint = get_device_fingerprint(request)
        self.request_id = request.scope.get("state", {}).get("request_id", "unknown")

    def to_dict(self) -> dict:
        return {
            "ip_address": self.ip_address,
            "user_agent": self.user_agent,
            "device_fingerprint": self.device_fingerprint,
            "request_id": self.request_id,
        }


def security_event(request: Request, event: str, level: int = logging.INFO, **fields) -> None:
    extra = " ".join(f"{k}={v}" for k, v in fields.items() if v is not None)
    security_logger.log(
        level,
        "security_event=%s ip=%s method=%s path=%s request_id=%s %s",
        event,
        get_client_ip(request),
        request.method,
        request.url.path,
        request.scope.get("state", {}).get("request_id", "-"),
        extra,
    )


def note_denial(request: Request, status_code: int) -> None:
    security_event(request, "denied", logging.WARNING, status=status_code)
    ip = get_client_ip(request)
    try:
        within = limiter.limiter.hit(_SUSPICIOUS_IP_LIMIT, "denials", ip)
        remaining = limiter.limiter.get_window_stats(_SUSPICIOUS_IP_LIMIT, "denials", ip).remaining
    except Exception:
        logger.exception("Could not count denial for %s", ip)
        return
    if within and remaining == 0:
        security_event(request, "suspicious_ip", logging.CRITICAL, limit=settings.SUSPICIOUS_IP_DENIAL_LIMIT)
