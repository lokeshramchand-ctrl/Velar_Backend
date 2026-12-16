import re
from datetime import UTC, date, datetime
from enum import Enum
from typing import Annotated

from pydantic import AfterValidator, BaseModel, ConfigDict, EmailStr, Field, StringConstraints, field_validator

_CONTROL_CHARS = re.compile(r"[\x00-\x1f\x7f-\x9f\u200b-\u200f\u202a-\u202e\u2066-\u2069]")


def _single_line(v: str) -> str:
    if _CONTROL_CHARS.search(v):
        raise ValueError("must not contain control characters")
    return v


def SingleLine(max_length: int):  # noqa: N802 - used like a type
    return Annotated[
        str,
        StringConstraints(strip_whitespace=True, min_length=1, max_length=max_length),
        AfterValidator(_single_line),
    ]


class CoreModel(BaseModel):
    model_config = ConfigDict(populate_by_name=True, arbitrary_types_allowed=True)


class UserRole(str, Enum):
    USER = "user"
    ADMIN = "admin"


class User(CoreModel):
    id: str | None = Field(alias="_id", default=None)
    email: EmailStr
    hashed_password: str
    full_name: str | None = None
    is_active: bool = True
    role: UserRole = UserRole.USER
    created_at: datetime = Field(default_factory=lambda: datetime.now(UTC))
    updated_at: datetime = Field(default_factory=lambda: datetime.now(UTC))

    def to_public(self) -> "UserPublic":
        return UserPublic(
            id=self.id, email=self.email, full_name=self.full_name,
            is_active=self.is_active,
            created_at=self.created_at,
        )


class UserPublic(BaseModel):
    id: str
    email: EmailStr
    full_name: str | None
    is_active: bool
    created_at: datetime


class RegisterRequest(BaseModel):
    email: EmailStr
    password: str = Field(..., min_length=8, max_length=128)

    @field_validator("email")
    @classmethod
    def _normalize_email(cls, v: str) -> str:
        return v.lower()


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(..., min_length=1, max_length=128)

    @field_validator("email")
    @classmethod
    def _normalize_email(cls, v: str) -> str:
        return v.lower()


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"  # noqa: S105 - the OAuth2/RFC 6750 scheme name, not a credential
    expires_in: int = Field(description="Access token lifetime in seconds")


class RefreshRequest(BaseModel):
    refresh_token: str = Field(..., min_length=1, max_length=1024)


class LogoutRequest(BaseModel):
    refresh_token: str = Field(..., min_length=1, max_length=1024)

class TransactionType(str, Enum):
    DEBIT = "DEBIT"
    CREDIT = "CREDIT"


class TransactionStatus(str, Enum):
    SUCCESS = "SUCCESS"
    FAILED = "FAILED"
    PENDING = "PENDING"


class Transaction(CoreModel):
    id: str | None = Field(alias="_id", default=None)
    raw_text: str
    merchant: str | None = None
    amount: float
    category: str | None = None
    user_id: str = "system_user"
    timestamp: datetime = Field(default_factory=lambda: datetime.now(UTC))

    statement_id: str | None = None
    transaction_type: TransactionType = TransactionType.DEBIT
    status: TransactionStatus = TransactionStatus.SUCCESS
    counterparty_raw: str | None = None
    reference_number: str | None = None
    bank: str | None = None
    account_last4: str | None = None
    payment_method: str = "UPI"
    categorization_confidence: float | None = None

class TransactionCategory(str, Enum):
    FOOD = "Food"
    TRAVEL = "Travel"
    ENTERTAINMENT = "Entertainment"
    BILLS = "Bills"
    FRIENDS = "Friends"
    EDUCATION = "Education"
    HEALTHCARE = "Healthcare"
    SUBSCRIPTION = "Subscription"
    SHOPPING = "Shopping"
    UTILITY = "Utility"
    INCOME = "Income"
    UNKNOWN = "Unknown"

class BehaviorPattern(BaseModel):
    id: str | None = Field(alias="_id", default=None)
    merchant_name: str

    avg_amount: float
    median_amount: float
    variance: float
    std_dev: float

    preferred_hour: int
    time_bucket_distribution: dict[str, float]
    weekday_distribution: list[float]
    daily_frequency: float
    weekly_frequency: float

    periodicity_score: float
    entropy_score: float
    last_updated: datetime = Field(default_factory=lambda: datetime.now(UTC))

    def to_embedding_text(self) -> str:
        return (
            f"Behavior footprint for {self.merchant_name}: "
            f"Average transaction amount is {self.avg_amount:.2f} with a standard deviation of {self.std_dev:.2f}. "
            f"Preferred time of day is {self.preferred_hour}:00. "
            f"Weekly transaction frequency is {self.weekly_frequency:.2f}. "
            f"Periodicity score is {self.periodicity_score:.2f} (1.0 means highly predictable)."
        )


class StatementStatus(str, Enum):
    PENDING = "PENDING"
    PROCESSING = "PROCESSING"
    COMPLETED = "COMPLETED"
    FAILED = "FAILED"


class JobStatus(str, Enum):
    QUEUED = "QUEUED"
    RUNNING = "RUNNING"
    COMPLETED = "COMPLETED"
    FAILED = "FAILED"


class JobType(str, Enum):
    STATEMENT_PROCESSING = "STATEMENT_PROCESSING"


class InsightSeverity(str, Enum):
    INFO = "INFO"
    POSITIVE = "POSITIVE"
    WARNING = "WARNING"


class CategoryBreakdownItem(BaseModel):
    category: str
    total_amount: float
    count: int


class MerchantSpendItem(BaseModel):
    merchant: str
    total_amount: float
    count: int


class DailyTrendItem(BaseModel):
    date: date
    total_amount: float
    count: int


class StatementAnalytics(BaseModel):
    total_spend: float = 0.0
    total_income: float = 0.0
    net: float = 0.0
    average_transaction_value: float = 0.0
    transaction_count: int = 0
    failed_transaction_count: int = 0
    category_breakdown: list[CategoryBreakdownItem] = Field(default_factory=list)
    top_merchants: list[MerchantSpendItem] = Field(default_factory=list)
    daily_trend: list[DailyTrendItem] = Field(default_factory=list)
    generated_at: datetime = Field(default_factory=lambda: datetime.now(UTC))


class InsightItem(BaseModel):
    type: str
    message: str
    severity: InsightSeverity = InsightSeverity.INFO


class Statement(CoreModel):
    id: str | None = Field(alias="_id", default=None)
    user_id: str
    original_filename: str
    file_size_bytes: int
    page_count: int | None = None
    pdf_metadata: dict[str, str] | None = None
    gridfs_file_id: str | None = None

    period_start: date
    period_end: date

    declared_sent_amount: float | None = None
    declared_received_amount: float | None = None
    computed_sent_amount: float | None = None
    computed_received_amount: float | None = None
    reconciliation_ok: bool | None = None

    transaction_count: int = 0
    processing_status: StatementStatus = StatementStatus.PENDING
    current_job_id: str | None = None
    error_message: str | None = None

    analytics: StatementAnalytics | None = None
    insights: list[InsightItem] = Field(default_factory=list)
    analytics_version: str = "1.0"

    uploaded_at: datetime = Field(default_factory=lambda: datetime.now(UTC))
    processing_started_at: datetime | None = None
    processing_completed_at: datetime | None = None
    processing_duration_ms: int | None = None


class Job(CoreModel):
    id: str | None = Field(alias="_id", default=None)
    user_id: str
    job_type: JobType
    resource_type: str = "statement"
    resource_id: str
    status: JobStatus = JobStatus.QUEUED
    stage: str | None = None
    progress_percent: int = 0
    error_message: str | None = None
    created_at: datetime = Field(default_factory=lambda: datetime.now(UTC))
    started_at: datetime | None = None
    completed_at: datetime | None = None


class StatementUploadResponse(BaseModel):
    statement_id: str
    job_id: str
    status: StatementStatus


class StatementResponse(BaseModel):
    id: str
    original_filename: str
    file_size_bytes: int
    page_count: int | None
    period_start: date
    period_end: date
    declared_sent_amount: float | None
    declared_received_amount: float | None
    computed_sent_amount: float | None
    computed_received_amount: float | None
    reconciliation_ok: bool | None
    transaction_count: int
    processing_status: StatementStatus
    current_job_id: str | None
    error_message: str | None
    analytics_version: str
    uploaded_at: datetime
    processing_completed_at: datetime | None
    processing_duration_ms: int | None


class StatementListResponse(BaseModel):
    items: list[StatementResponse]
    page: int
    page_size: int
    total: int
    total_pages: int


class TransactionResponse(BaseModel):
    id: str
    statement_id: str | None
    timestamp: datetime
    merchant: str | None
    category: str | None
    amount: float
    transaction_type: TransactionType
    status: TransactionStatus
    counterparty_raw: str | None
    reference_number: str | None
    bank: str | None
    account_last4: str | None
    payment_method: str
    categorization_confidence: float | None = None


class TransactionListResponse(BaseModel):
    items: list[TransactionResponse]
    page: int
    page_size: int
    total: int
    total_pages: int


class StatementAnalyticsResponse(StatementAnalytics):
    statement_id: str


class StatementInsightsResponse(BaseModel):
    statement_id: str
    insights: list[InsightItem]


class JobResponse(BaseModel):
    id: str
    job_type: JobType
    resource_type: str
    resource_id: str
    status: JobStatus
    stage: str | None
    progress_percent: int
    error_message: str | None
    created_at: datetime
    started_at: datetime | None
    completed_at: datetime | None
