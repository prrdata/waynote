"""Citation-locked batch summarization guard.

Enforces: AI summarizes retrieved facts ONLY and never invents claims.
Any sentence lacking an explicit [source_fact_id] citation is rejected and routed
to the human fact_reviews queue before pack publication.
"""
import re
from typing import Dict, List, Tuple

CITATION_RE = re.compile(r"\[([a-zA-Z0-9_-]+)\]")


def validate_ai_summary(summary_text: str, retrieved_fact_ids: set[str]) -> Tuple[bool, List[str]]:
    sentences = [s.strip() for s in re.split(r"(?<=[.!?])\s+", summary_text.strip()) if s.strip()]
    issues: List[str] = []
    if not sentences:
        return False, ["Empty summary"]
    for idx, sent in enumerate(sentences, 1):
        refs = CITATION_RE.findall(sent)
        if not refs:
            issues.append(f"Sentence {idx} has no citation tag: {sent}")
        for r in refs:
            if r not in retrieved_fact_ids:
                issues.append(f"Sentence {idx} cites unknown fact id '{r}'")
    return len(issues) == 0, issues


def verify_two_source_history(sources: List[Dict[str, str]]) -> Tuple[bool, str]:
    distinct_types = {s["source_type"] for s in sources if s.get("source_type")}
    if len(distinct_types) < 2:
        return False, f"Need >=2 independent source types; found {sorted(distinct_types)}"
    return True, "verified"
