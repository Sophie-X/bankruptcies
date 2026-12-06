# Load logic

`scripts/ingest.py` fetches the CBS tables and writes them to `bronze`. It is the only Python in the pipeline: every transformation after bronze is SQL.

## Several source tables, one method

`main` loops over `TABLE_IDS` and runs the same steps for each table: lookups, periods to load, download, restore codes, write. Every function takes the table id as a parameter, so nothing in the load is specific to one table. Adding a CBS table means adding its id to the list (and, if it has a new dimension, one line to `KEY_COLUMNS`).

- **Per table:** its own bronze tables, its own rows in both control tables (column `table_loaded`), its own transaction and its own run log row with its own `started_at`.
- **Nothing to load** for a table skips to the next one (`continue`), so a quiet table never stops the others.
- **A table that fails** stops the run. Tables earlier in the list are already committed; the failing table's transaction rolls back completely. Running again is safe: finished tables load incrementally, the failed table picks up where it was. (A failed table is not logged yet: see [roadmap → log failed runs](roadmap.md#roadmap).)
- **First run per table:** a table with no rows in `control.load_periods` gets a full download, even when another table is already loaded.

Measured 2026-11-20: first run 337,032 rows for 302 periods (`82244ENG`) and 3,112 rows for 778 periods (`83085ENG`), both `full`; second run 3,348 rows for 3 periods and 52 rows for 13 periods, both `incremental`.

## Lookups: SCD Type 1

The lookup tables (`bronze.raw_<table id>_periods`, `_sectorbranchessic2008`, `_typeofbankruptcy`, `_categorygroups`) are reloaded in full on every run, without history.

- **Which lookups:** every dimension and time dimension in the table's `DataProperties`, plus `CategoryGroups`. A lookup that comes back empty (as `CategoryGroups` does for `83085ENG`, which has no sectors) is skipped with a printed message instead of creating an empty table.

- SIC 2008 is a fixed classification: a code always means the same sector. CBS only changes the wording of titles, and no analysis needs the old wording. Type 2 history would add complexity and no value.
- **The assumption this rests on, and its risk.** The fact stores only codes, and final periods are never reloaded. If CBS ever reused a code for a different sector, period or type, every final period loaded under the old meaning would silently join to the new one, while new and provisional periods would be correct: one sector's history stitched onto another's. Within SBI 2008 this should not happen (CBS publishes a new table for a new classification rather than reusing codes; see *SBI 2025 transition* under [known issues](roadmap.md#known-issues--to-check)). It is not prevented, only detected: see the code meaning drift check in [QA](qa.md). If that check ever fires for real, SCD Type 2 (or a validity period on the dimension) becomes worth its complexity.
- The load does `TRUNCATE` + append, **not** `to_sql(if_exists='replace')`. `replace` drops the table, and that fails as soon as a silver view depends on it.
- **Column types:** before writing, `df.convert_dtypes()` gives every column the best nullable type. Without it, pandas turns an integer column with nulls (such as `parentid`) into floats (`2.0`), and Postgres stores it as `double precision`. With it, ids arrive as `bigint` (`int8`). This keeps the type CBS sends; it is not a transformation.
- **Types are fixed when a table is created.** `TRUNCATE` + append keeps the existing table and its column types, and `to_sql` never changes them. A type change in the ingest therefore only reaches Postgres after a one-time rebuild: drop the dependent silver views, drop the lookup table, run the ingest, recreate the views. (`ALTER COLUMN ... TYPE` is no shortcut: Postgres refuses it for columns that a view uses.) A fresh database gets the right types on the first run.

## Facts: incremental load with a control table

On each run:

1. Get the current status of each period from the CBS `Periods` metadata.
2. Compare it with `control.load_periods` (only the rows of this table: `WHERE table_loaded = :table_id`), which holds the status each period had when it was last loaded.
3. Select a period for (re)load if one of these is true:
   - **New**: the period is not in the control table yet.
   - **Provisional**: its status at CBS is not `Definitief`.
   - **Status changed**: the status differs from the last load (for example provisional → `Definitief`).
4. Download the selected periods. On the first run (empty control table), download the full table in one call, which is faster. On later runs, download in batches of 12 periods with an OData filter (`Periods eq '…' or …`).
5. Restore the codes (`add_keys`): map each row's period, sector and type title to its key (`period_key`, `sector_key`, `type_key`) with the lookups from the same run. Which CBS dimension becomes which key column is set once in the constant `KEY_COLUMNS`; `add_keys` loops over it and skips the dimensions a table does not have (`83085ENG` has no sector). If any title cannot be mapped, the run stops with an error before anything is written. The missing-key check only looks at the key columns that were actually created.
6. In **one transaction**: delete the selected periods from `bronze.raw_<table id>_facts` and append the new rows. Then replace this table's entries for those periods in `control.load_periods` (delete filtered on period **and** `table_loaded`), with `loaded_at` and `table_loaded` set, and write the run log row.

If any step in the transaction fails, neither the facts nor the control tables change. This keeps the two in sync.

**Control tables, per source table.** `control.load_periods` has primary key (`table_loaded`, `period_key`), because the same period has its own status and load time in each table. `control.load_runs` has a `table_loaded` column too.

First run on 2026-11-06: 301 periods new, 3 provisional, 301 of 301 loaded (335,916 rows).

Rebuild on a fresh database (new computer, 2026-11-22), with two source tables:

| Run | Table | Periods loaded | Rows written | Check |
|---|---|---|---|---|
| 1 (full) | `82244ENG` | 302 | 337,032 | +1 month since 2026-11-06: +1,116 rows = 372 sectors × 3 types |
| 1 (full) | `83085ENG` | 778 | 3,112 | 778 periods × 4 types, no sector dimension |
| 2 (incremental) | `82244ENG` | 3 | 3,348 | 3 provisional periods × 1,116 |
| 2 (incremental) | `83085ENG` | 13 | 52 | 13 provisional periods × 4 types |

The second run reloads only the provisional periods, so the incremental load works from an empty control table. `83085ENG` has more provisional periods than `82244ENG` (13 vs 3). Checked in `bronze.raw_83085eng_periods`: they are all of 2026 so far (`2026MM01`–`2026MM10` and `2026KW01`–`2026KW03`, status `Voorlopig`). CBS keeps this table provisional for the whole current year, while `82244ENG` only keeps its most recent periods provisional. The load handles both the same way: it follows the status CBS gives each period.

## Planned: schema-change guard

Each fact table should keep at least the rows it had (for `82244ENG` at least 337,032 on 2026-11-20). With several tables the minimum has to be stored per table. If a download returns significantly fewer, CBS has probably changed the table structure. The run must then stop with a warning instead of loading. *(Described in the notebook, not implemented yet.)*
