import json
import logging
import re
from pathlib import Path

logger = logging.getLogger(__name__)

BASE_DIR = Path(__file__).resolve().parent.parent
ALIASES_FILE = BASE_DIR / "merchant_aliases.json"

KEYWORD_CATEGORIES = [
    (re.compile(rf"\b(?:{words})\b", re.IGNORECASE), category)
    for words, category in [
        (r"canteen|cafe|restaurant|hotel|dhaba|bakery|bakers|sweets|tea\s*stall|tiffins?|biryani|juice\s*(?:centre|center|shop)|foods?|kitchen|pizza", "Food"),
        (r"fashions?|fancy|garments|textiles|clothing|footwear|mart|supermarket|kirana|general\s*stores?|retail|electronics", "Shopping"),
        (r"pharmacy|medicals?|chemists?|hospital|clinic|diagnostics|dental", "Healthcare"),
        (r"petrol|fuel|filling\s*station|travels|cabs|taxi|parking", "Travel"),
    ]
]

class RuleEngine:
    def __init__(self):
        self.rules = self._load_rules()
        self._compile_patterns()

    def _load_rules(self) -> dict:
        try:
            with open(ALIASES_FILE) as f:
                logger.info("Loaded merchant aliases.")
                return json.load(f)
        except FileNotFoundError:
            logger.warning(f"Aliases file not found at {ALIASES_FILE}. Starting with empty rules.")
            return {}

    def _compile_patterns(self):
        self.compiled_rules = {}
        for alias, data in self.rules.items():
            pattern = re.compile(rf"\b{re.escape(alias)}\b", re.IGNORECASE)
            self.compiled_rules[pattern] = data

    def categorize(self, text: str) -> dict:
        for pattern, data in self.compiled_rules.items():
            if pattern.search(text):
                return {
                    "merchant": data["merchant"],
                    "category": data["category"],
                    "confidence": 0.95
                }

        fallback_merchant = text.strip() or "Unknown"

        for pattern, category in KEYWORD_CATEGORIES:
            if pattern.search(text):
                return {"merchant": fallback_merchant, "category": category, "confidence": 0.6}

        return {
            "merchant": fallback_merchant,
            "category": "Uncategorized",
            "confidence": 0.0
        }

rule_engine = RuleEngine()
