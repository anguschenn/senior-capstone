"""One-time cleanup for the duplicate-categories bug (see 020_categories_unique_per_user.sql).

A check-then-insert race in CategoryService.ensureBaseCategories let two
overlapping syncs both create a full set of preset categories for the same
user, leaving two rows per category name. The Budget page renders one card
per row, so every category showed up twice.

For each duplicate (user_id, normalized name) group, this keeps the row with
the most budgets history (the original) and deletes the other (the race's
extra copy). The live budgets.category_id foreign key does NOT cascade (the
first run of this script hit "violates foreign key constraint
budgets_category_id_fkey" -- schema.sql's "on delete cascade" on that column
doesn't match what's actually deployed), so this explicitly deletes the
loser's dependent rows in budget_suggestions, budget_alerts and budgets
before deleting the category itself. category_match_rules stores the
category as text, not an id, so it's untouched either way.

Run this BEFORE 020_categories_unique_per_user.sql -- that migration's unique
index fails to create while duplicates exist. Requires SUPABASE_URL and
SUPABASE_KEY (a service-role key) in the environment or python/.env.

Usage:
    cd python && .venv/bin/python3 ../db/migrations/020_dedupe_categories.py          # dry run (default)
    cd python && .venv/bin/python3 ../db/migrations/020_dedupe_categories.py --apply  # actually deletes
"""

import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent.parent / "python"))

from supabase_repo import supabase  # noqa: E402


def normalize(name):
    return re.sub(r"\s+", " ", (name or "").strip().lower())


def group_duplicates(categories, budgets):
    """Pure grouping/selection logic, kept separate from the network calls in
    find_duplicate_groups so it can be unit tested without hitting Supabase."""
    months_by_category = defaultdict(set)
    for b in budgets:
        months_by_category[b["category_id"]].add(b["month_year"])

    by_user_name = defaultdict(list)
    for c in categories:
        by_user_name[(c["user_id"], normalize(c["name"]))].append(c)

    groups = []
    for (user_id, name), rows in sorted(by_user_name.items()):
        if len(rows) < 2:
            continue
        rows_sorted = sorted(rows, key=lambda c: -len(months_by_category[c["id"]]))
        keep, *losers = rows_sorted
        groups.append(
            {
                "user_id": user_id,
                "name": name,
                "keep": keep,
                "keep_months": len(months_by_category[keep["id"]]),
                "losers": [
                    {"row": loser, "months": len(months_by_category[loser["id"]])}
                    for loser in losers
                ],
            }
        )
    return groups


def find_duplicate_groups():
    categories = supabase.table("categories").select("id,user_id,name").execute().data
    budgets = supabase.table("budgets").select("id,category_id,month_year").execute().data
    return group_duplicates(categories, budgets)


def main():
    apply = "--apply" in sys.argv
    groups = find_duplicate_groups()

    if not groups:
        print("No duplicate categories found. Nothing to do.")
        return

    print(f"Found {len(groups)} duplicate category group(s):\n")
    for g in groups:
        print(f"  user {g['user_id']} / \"{g['name']}\"")
        print(f"    keep   {g['keep']['id']}  ({g['keep_months']} budget months)")
        for loser in g["losers"]:
            print(
                f"    delete {loser['row']['id']}  ({loser['months']} budget months)"
            )
        print()

    if not apply:
        print("Dry run only -- no changes made. Re-run with --apply to delete the losers.")
        return

    deleted = 0
    for g in groups:
        for loser in g["losers"]:
            loser_id = loser["row"]["id"]
            sugg = (
                supabase.table("budget_suggestions")
                .delete()
                .eq("category_id", loser_id)
                .execute()
            )
            alerts = (
                supabase.table("budget_alerts")
                .delete()
                .eq("category_id", loser_id)
                .execute()
            )
            buds = (
                supabase.table("budgets")
                .delete()
                .eq("category_id", loser_id)
                .execute()
            )
            supabase.table("categories").delete().eq("id", loser_id).execute()
            deleted += 1
            print(
                f"Deleted category {loser_id} (\"{g['name']}\") -- "
                f"{len(buds.data)} budgets, {len(alerts.data)} alerts, "
                f"{len(sugg.data)} suggestions"
            )

    print(f"\nDone. Deleted {deleted} duplicate categories row(s).")


if __name__ == "__main__":
    main()
