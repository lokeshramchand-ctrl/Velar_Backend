import asyncio
import logging
import time

from ai.vector_store import VectorStore, vector_store
from analytics.anomaly_detection import AnomalyDetector, anomaly_detector
from analytics.statement_analytics import StatementAnalyticsEngine, statement_analytics_engine
from behaviour.behavior_engine import BehaviorEngine, behavior_engine
from database.mongo import db
from insights.statement_insights import StatementInsightGenerator, statement_insight_generator
from models.schemas import BehaviorPattern, TransactionType
from repositories.job_repository import JobRepository, job_repo
from repositories.statement_repository import StatementRepository, statement_repo
from repositories.transaction_repository import TransactionRepository, transaction_repo
from statements.pdf_parser import statement_parser
from statements.reconciliation import Reconciler
from statements.transaction_builder import TransactionBuilder, transaction_builder

logger = logging.getLogger(__name__)


class StatementService:
    """The processing pipeline, run as a FastAPI BackgroundTask after
    POST /statements/upload has returned 202. PDF validation already happened
    in the upload handler, so by here the text is known-good and the only
    failures are internal ones. There is no request to answer, so a failure is
    written onto the Job and Statement documents (generic message persisted,
    full detail logged) - which is what the polling contract GET /jobs/{id} is for.
    """

    def __init__(
        self,
        statements: StatementRepository,
        transactions: TransactionRepository,
        jobs: JobRepository,
        builder: TransactionBuilder,
        behaviour: BehaviorEngine,
        vectors: VectorStore,
        analytics: StatementAnalyticsEngine,
        anomalies: AnomalyDetector,
        insights: StatementInsightGenerator,
    ) -> None:
        self._statements = statements
        self._transactions = transactions
        self._jobs = jobs
        self._builder = builder
        self._behaviour = behaviour
        self._vectors = vectors
        self._analytics = analytics
        self._anomalies = anomalies
        self._insights = insights

    async def process_statement(self, statement_id: str, job_id: str, full_text: str) -> None:
        started = time.monotonic()
        prior_owners: list[str] = []
        try:
            statement = await self._statements.get_by_id(statement_id)
            if statement is None:
                logger.error("Statement %s vanished before processing could start.", statement_id)
                return
            if not await self._jobs.claim_and_mark_running(job_id, "parsing"):
                logger.info("Job %s already claimed or finished - skipping.", job_id)
                return
            await self._statements.mark_processing(statement_id)

            # CPU-bound, so off the event loop: the server stays responsive meanwhile.
            records = await asyncio.to_thread(statement_parser.parse_transactions, full_text)
            await self._jobs.update_progress(job_id, "categorizing", 20)
            transactions = await asyncio.to_thread(
                self._builder.build_all, statement.user_id, statement_id, records
            )

            await self._jobs.update_progress(job_id, "persisting_transactions", 40)
            # Re-uploads and overlaps move shared rows to this (newest) statement;
            # the statements that lose them are refreshed afterwards so their numbers stay true.
            prior_owners = await self._transactions.prior_owner_statement_ids(transactions, statement_id)
            await self._transactions.bulk_upsert(transactions)

            await self._jobs.update_progress(job_id, "profiling_merchants", 55)
            merchants = await self._transactions.get_distinct_debit_merchants(statement_id)
            await self._profile_merchants(merchants)

            await self._jobs.update_progress(job_id, "generating_embeddings", 70)
            await self._embed_merchants(merchants)

            await self._jobs.update_progress(job_id, "computing_analytics", 85)
            analytics = await self._analytics.compute(statement.user_id, statement_id)
            previous = await self._statements.get_previous_completed(statement.user_id, statement_id)

            await self._jobs.update_progress(job_id, "generating_insights", 95)
            insights = await self._insights.generate(
                analytics, previous_analytics=previous.analytics if previous else None
            )
            insights += await self._anomalies.flag_statement(statement.user_id, statement_id)

            sent = round(sum(t.amount for t in transactions if t.transaction_type == TransactionType.DEBIT), 2)
            received = round(sum(t.amount for t in transactions if t.transaction_type == TransactionType.CREDIT), 2)
            await self._statements.mark_completed(
                statement_id,
                transaction_count=len(transactions),
                computed_sent_amount=sent,
                computed_received_amount=received,
                reconciliation_ok=Reconciler.check(statement, sent, received),
                analytics=analytics,
                insights=insights,
                processing_duration_ms=int((time.monotonic() - started) * 1000),
            )
            await self._jobs.mark_completed(job_id)
            await self._refresh_prior_owners(prior_owners)
            logger.info("Statement %s processed (%d transactions).", statement_id, len(transactions))

        except Exception:
            logger.exception("Statement processing failed for statement %s", statement_id)
            message = "Statement processing failed due to an internal error."
            await self._statements.mark_failed(statement_id, message)
            await self._jobs.mark_failed(job_id, message)
            # Rows this attempt already took over left their old owners.
            await self._refresh_prior_owners(prior_owners)

    async def _profile_merchants(self, merchants: list[str]) -> None:
        for name in merchants:
            try:
                await self._behaviour.profile_merchant_behavior(name)
            except Exception:
                logger.warning("Behavior profiling failed for '%s' - continuing.", name, exc_info=True)

    async def _embed_merchants(self, merchants: list[str]) -> None:
        """A Milvus/Ollama outage degrades a statement to "completed without
        AI enrichment" instead of failing it: transactions and analytics are
        the core value and need neither."""
        if not self._vectors.connected:
            logger.warning("Milvus not connected - skipping embedding sync.")
            return
        for name in merchants:
            try:
                doc = await db.behavior_patterns.find_one({"merchant_name": name})
                if doc:
                    doc["_id"] = str(doc["_id"])
                    pattern = BehaviorPattern(**doc)
                    await self._vectors.upsert(pattern.id, pattern.merchant_name, pattern.to_embedding_text())
            except Exception:
                logger.warning("Embedding sync failed for '%s' - continuing.", name, exc_info=True)

    async def _refresh_prior_owners(self, statement_ids: list[str]) -> None:
        """Best effort: a failure here must not fail the upload that triggered it."""
        for statement_id in statement_ids:
            try:
                statement = await self._statements.get_by_id(statement_id)
                if statement is None:
                    continue
                count, sent, received = await self._transactions.totals_for_statement(statement_id)
                await self._statements.refresh_totals(
                    statement_id,
                    transaction_count=count,
                    computed_sent_amount=sent,
                    computed_received_amount=received,
                    reconciliation_ok=Reconciler.check(statement, sent, received),
                    analytics=await self._analytics.compute(statement.user_id, statement_id),
                )
            except Exception:
                logger.exception("Could not refresh statement %s after a newer upload took some of its rows.", statement_id)

    async def fail_interrupted_jobs(self) -> None:
        """Startup sweep: anything unfinished belonged to a process that died."""
        message = "Processing was interrupted by a server restart."
        await self._jobs.fail_unfinished(message)
        await self._statements.fail_unfinished(message)


statement_service = StatementService(
    statement_repo,
    transaction_repo,
    job_repo,
    transaction_builder,
    behavior_engine,
    vector_store,
    statement_analytics_engine,
    anomaly_detector,
    statement_insight_generator,
)
