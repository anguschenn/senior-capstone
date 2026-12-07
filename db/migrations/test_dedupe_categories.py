"""Unit tests for 020_dedupe_categories.py's pure grouping/selection logic.

No network access: group_duplicates takes plain category/budget rows and is
tested directly, including the real shape of the bug this script fixed (two
rows per preset category, the original with Jan-Dec history, the race's
extra copy with only Nov-Dec).

Usage: cd db/migrations && /path/to/python3 -m pytest test_dedupe_categories.py -q
  (or plain `python3 -m unittest test_dedupe_categories.py` -- no pytest required)
"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from importlib import import_module

dedupe = import_module("020_dedupe_categories")


def cat(cat_id, user_id, name):
    return {"id": cat_id, "user_id": user_id, "name": name}


def bud(category_id, month_year):
    return {"id": f"b-{category_id}-{month_year}", "category_id": category_id, "month_year": month_year}


class GroupDuplicatesTests(unittest.TestCase):
    def test_no_duplicates_returns_no_groups(self):
        categories = [cat("c1", "u1", "Food"), cat("c2", "u1", "Shopping")]
        budgets = [bud("c1", "2026-12"), bud("c2", "2026-12")]
        self.assertEqual(dedupe.group_duplicates(categories, budgets), [])

    def test_reproduces_the_real_bug_shape(self):
        """The original ("c1") has Jan-Dec history; the race's duplicate
        ("c2") only exists from November on. keep must be the one with more
        history, regardless of insertion order."""
        categories = [cat("c2", "u1", "Food"), cat("c1", "u1", "Food")]
        original_months = ["2026-01", "2026-02", "2026-04", "2026-08", "2026-09", "2026-10", "2026-11", "2026-12"]
        budgets = [bud("c1", m) for m in original_months] + [
            bud("c2", "2026-11"),
            bud("c2", "2026-12"),
        ]
        groups = dedupe.group_duplicates(categories, budgets)
        self.assertEqual(len(groups), 1)
        g = groups[0]
        self.assertEqual(g["keep"]["id"], "c1")
        self.assertEqual(g["keep_months"], 8)
        self.assertEqual([loser["row"]["id"] for loser in g["losers"]], ["c2"])
        self.assertEqual(g["losers"][0]["months"], 2)

    def test_matches_by_normalized_name_not_exact_text(self):
        """Whitespace/case differences still count as the same category --
        this is what let the original check-then-insert race miss them too."""
        categories = [
            cat("c1", "u1", "Bills & Utilities"),
            cat("c2", "u1", "  bills   &  utilities  "),
        ]
        budgets = [bud("c1", "2026-01"), bud("c1", "2026-12"), bud("c2", "2026-12")]
        groups = dedupe.group_duplicates(categories, budgets)
        self.assertEqual(len(groups), 1)
        self.assertEqual(groups[0]["keep"]["id"], "c1")

    def test_different_users_with_the_same_category_name_are_not_grouped(self):
        categories = [cat("c1", "u1", "Food"), cat("c2", "u2", "Food")]
        budgets = [bud("c1", "2026-12"), bud("c2", "2026-12")]
        self.assertEqual(dedupe.group_duplicates(categories, budgets), [])

    def test_three_copies_keeps_the_one_with_most_history_deletes_both_others(self):
        categories = [cat("c1", "u1", "Food"), cat("c2", "u1", "Food"), cat("c3", "u1", "Food")]
        budgets = [
            bud("c1", "2026-01"),
            bud("c1", "2026-12"),
            bud("c2", "2026-12"),
            bud("c3", "2026-11"),
            bud("c3", "2026-12"),
        ]
        groups = dedupe.group_duplicates(categories, budgets)
        self.assertEqual(len(groups), 1)
        g = groups[0]
        self.assertEqual(g["keep"]["id"], "c1")
        loser_ids = {loser["row"]["id"] for loser in g["losers"]}
        self.assertEqual(loser_ids, {"c2", "c3"})

    def test_a_category_with_no_budget_rows_at_all_still_groups(self):
        categories = [cat("c1", "u1", "Food"), cat("c2", "u1", "Food")]
        groups = dedupe.group_duplicates(categories, budgets=[])
        self.assertEqual(len(groups), 1)
        self.assertEqual(groups[0]["keep_months"], 0)
        self.assertEqual(groups[0]["losers"][0]["months"], 0)


if __name__ == "__main__":
    unittest.main()
