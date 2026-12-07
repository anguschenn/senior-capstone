-- 020_categories_unique_per_user.sql
--
-- ensureBaseCategories (CategoryService) and createCustomCategory both do a
-- plain check-then-insert: query for an existing row by normalized name, then
-- insert whatever's missing. With no DB-level constraint, two overlapping
-- calls (two tabs, a hot-reload racing a real sync, two devices syncing at
-- once) can both see "nothing exists yet" and both insert, leaving two
-- categories rows with the same name for the same user. The Budget page then
-- renders one card per row, so the same category shows twice.
--
-- This index makes that race impossible to repeat: a second insert for the
-- same (user_id, normalized name) now fails at the database instead of
-- silently succeeding. The expression mirrors the app's own
-- normalizeCategoryKey (ssdemo_1/lib/utils/formatters.dart): trim, collapse
-- internal whitespace, lowercase.
--
-- Run 020_dedupe_categories.py first if any duplicates already exist --
-- this index's CREATE will fail while they do.
--
-- Idempotent and safe to re-run. Apply in the Supabase SQL editor.

begin;

create unique index if not exists idx_categories_user_id_name_unique
  on public.categories (
    user_id,
    lower(regexp_replace(trim(name), '\s+', ' ', 'g'))
  );

commit;
