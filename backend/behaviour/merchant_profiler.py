from statistics import mean, mode, pstdev

from database.mongo import db
from models.schemas import BehaviorPattern


class MerchantProfiler:
    async def profile(self, merchant_name: str) -> BehaviorPattern:
        transactions = [t async for t in db.transactions.find({"merchant": merchant_name})]
        if not transactions:
            raise ValueError(f"No transactions found for merchant: {merchant_name}")

        amounts = [t["amount"] for t in transactions]
        pattern = BehaviorPattern(
            merchant_name=merchant_name,
            avg_amount=mean(amounts),
            std_dev=pstdev(amounts),
            preferred_hour=mode(t["timestamp"].hour for t in transactions),
        )
        await db.behavior_patterns.update_one(
            {"merchant_name": merchant_name},
            {"$set": pattern.model_dump(by_alias=True, exclude={"id"})},
            upsert=True,
        )
        return pattern


merchant_profiler = MerchantProfiler()
