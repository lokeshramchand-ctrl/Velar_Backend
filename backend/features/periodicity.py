import math
from datetime import datetime


class PeriodicityExtractor:
    def calculate_periodicity(self, timestamps: list[datetime]) -> dict:
        not_periodic = {"periodicity_score": 0.0, "is_likely_subscription": False}

        sorted_times = sorted(set(timestamps))
        n = len(sorted_times)
        if n < 3:
            return not_periodic

        intervals = [(sorted_times[i] - sorted_times[i-1]).total_seconds() / 86400.0 for i in range(1, n)]

        avg_interval = sum(intervals) / len(intervals)

        if avg_interval < 1.0:
            return not_periodic

        interval_variance = sum((x - avg_interval) ** 2 for x in intervals) / len(intervals)
        interval_std_dev = math.sqrt(interval_variance)

        cv = interval_std_dev / avg_interval

        periodicity_score = 1.0 / (1.0 + cv)

        is_subscription = False
        if periodicity_score > 0.85:
            if (27 <= avg_interval <= 33) or (360 <= avg_interval <= 370):
                is_subscription = True

        return {
            "periodicity_score": round(periodicity_score, 4),
            "is_likely_subscription": is_subscription
        }

periodicity_extractor = PeriodicityExtractor()
