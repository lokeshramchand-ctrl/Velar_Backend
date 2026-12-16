from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):

    MONGODB_URI: str
    MONGODB_DB_NAME: str = "velar"
    MONGODB_SERVER_SELECTION_TIMEOUT_MS: int = 5000
    MONGODB_CONNECT_TIMEOUT_MS: int = 5000
    MONGODB_MAX_POOL_SIZE: int = 50
    MONGODB_REQUIRE_TLS: bool = True
    MONGODB_VALIDATE_TLS_CERTIFICATE: bool = True
    MILVUS_URI: str
    OLLAMA_URI: str | None = None
    OLLAMA_HOSTS: str | None = None
    EMBED_MODEL: str
    LLM_MODEL: str

    VELAR_API_KEY: str
    ADMIN_API_KEY: str | None = None
    JWT_SECRET_KEY: str
    JWT_ALGORITHM: str = "HS256"
    JWT_ACCESS_TOKEN_EXPIRE_MINUTES: int = 15
    JWT_REFRESH_TOKEN_EXPIRE_DAYS: int = 30

    ENVIRONMENT: str = "production"
    LOG_LEVEL: str = "INFO"
    ENFORCE_HTTPS: bool = True
    CORS_ORIGINS: str = ""

    MAX_REQUEST_BODY_BYTES: int = 20_000_000
    MAX_STATEMENT_PDF_BYTES: int = 10_000_000
    MIN_PASSWORD_LENGTH: int = 8
    MAX_PASSWORD_LENGTH: int = 128
    RATE_LIMIT_API_CALLS: str = "100/minute"
    LOGIN_FAILURE_LIMIT: str = "5/15minutes"
    LOGIN_FAILURE_LIMIT_ANY_IP: str = "50/15minutes"
    SUSPICIOUS_IP_DENIAL_LIMIT: str = "30/5minutes"

    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    @field_validator("JWT_SECRET_KEY")
    @classmethod
    def _require_strong_jwt_secret(cls, v: str) -> str:
        if len(v) < 32:
            raise ValueError("JWT_SECRET_KEY must be at least 32 characters (openssl rand -hex 32)")
        return v

    @property
    def ollama_hosts_list(self) -> list[str]:
        if self.OLLAMA_HOSTS:
            return [h.strip() for h in self.OLLAMA_HOSTS.split(",")]
        return []

    @property
    def cors_origin_list(self) -> list[str]:
        return [o.strip() for o in self.CORS_ORIGINS.split(",") if o.strip()]


settings = Settings()
