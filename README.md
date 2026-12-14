# Bankruptcies NL: an early-warning pipeline on CBS data

Which Dutch sectors are heading for more bankruptcies in the next three months? This project builds the data foundation and the model to answer that for a sector risk analyst at a trade credit insurer.

I write all the code myself; an AI assistant maintains the documentation.

**Stack:** Python for the ingest only · PostgreSQL for all transformations · statsmodels for the model (next)

**Built so far**
- **Incremental load** from the CBS OData API: final periods load once, only new and provisional periods reload, tracked in control tables, one transaction per table.
- **Medallion layers:** bronze (raw) → silver (star schema: one fact, three dimensions) → gold (analysis-ready views).
- **QA views after every load.** Every rule that drops or changes rows has a check that counts what it affected, so nothing is removed silently. Checks cover reconciliation with bronze, duplicates, unmatched keys, code meaning drift, complete monthly series and freshness.
- **A calendar-generated period dimension** with weekday counts (Tuesdays, Wednesdays and the holidays on them) and public holidays stored as rules, not hardcoded dates. Which days count as court session days is a rule decided downstream, not in the calendar.

**First finding**
Courts pronounce bankruptcies mostly on Tuesdays (CBS counts Tuesdays and Wednesdays as session days in its own correction, [confirmed by CBS](docs/findings.md#cbss-correction-method)). A month with five Tuesdays has about 17–18% more bankruptcies than a four-Tuesday month in the same year (national figures 2009–2025; 17 of 17 years for companies, 15 of 17 for sole proprietorships), so the model measures bankruptcies per court session day. [Details](docs/findings.md#the-five-tuesday-effect).

**CBS's own correction**
CBS publishes the same national figures corrected for court session days, but its method description gave no formula. Asked on 29 November, CBS answered on 9 December: session days are approximated by the Tuesdays and Wednesdays in a month, minus public holidays; only the bankruptcies on those days are scaled to a fixed multi-year average; a correction at year end makes the months add up to the annual total again; each type is corrected separately. CBS adds that the method gives different results on sector figures, because sectors can have different shares of bankruptcies on Tuesdays and Wednesdays, and that a revised method is expected in 2027. The next rebuild (v3) tests that stated rule against CBS's corrected figures, scored on a decision rule set before any results. [Details](docs/findings.md#cbss-correction-method).

**Model**
Specified and reviewed twice before any model ran, and committed first ([commit 97286d1](https://github.com/Sophie-X/bankruptcies/commit/97286d1)), so the history shows the design came before the results: a pooled negative binomial count model across all sectors, tested on held-out data from 2022 against naive baselines. [Specification](docs/model-spec.md).

**Status:** ingest, silver and gold are live. `dim_periods` holds weekday counts (Tuesdays, Wednesdays and their holidays), and the session-day analysis views read them, each rebuild version defining its own session days. Three QA files still read the old bronze table name. Next: those QA fixes, the session-day rebuild (v3: CBS's stated rule), the event thresholds and baselines, then model v1 ([roadmap](docs/roadmap.md)).

## Architecture

```
CBS OData API (TABLE_IDS: 82244ENG, 83085ENG)
        │  Python: cbsodata + pandas + SQLAlchemy, one pass per table
        ▼
┌─────────────────┐   ┌──────────────────────────────────────┐
│ control         │   │ bronze  (per table id, e.g. 82244eng)│
│ load_periods    │   │ raw_<id>_facts                       │
│ load_runs       │   │ raw_<id>_typeofbankruptcy            │
│ sector_levels   │   │ raw_<id>_sectorbranchessic2008       │
│ public_holidays │   │ raw_<id>_periods                     │
│ type_totals     │   │ raw_<id>_categorygroups              │
└─────────────────┘   └──────────────────────────────────────┘
  (rows tagged                   │  SQL
   table_loaded)                 ▼
                      silver (views)                     ──►  qa.*  (checks)
                      fact_bankruptcies
                      dim_periods  (calendar + control.public_holidays)
                      dim_sectors  (+ control.sector_levels)
                      dim_typesofbankruptcies
                                 │  SQL
                                 ▼
                      gold (views)                       analysis.*  (one-off questions,
                      bankruptcies_monthly_sbi_1                      nothing reads them)
```

Schemas and files: [docs/architecture.md](docs/architecture.md).

## Design principles

- **Python only fetches and loads. All transformations are in SQL.** Python reads from the CBS OData API and writes raw data to `bronze`. Silver and gold are SQL views/tables.
- **Incremental, not full refresh.** Final (`Definitief`) figures never change, so they are loaded once and then skipped. Only new or provisional periods are (re)loaded. A control table tracks this.
- **Join on codes, not on titles.** CBS sometimes rewords titles. Final periods are never reloaded, so they keep the title CBS used at the time they were loaded. A join on titles would then silently drop rows.
- **Silver is complete; gold is shaped for its use.** Silver keeps all sector levels and all period types, and only cleans, types and conforms the data. Choices made for a specific analysis (such as which sector level or period type to use) are made in gold.
- **Each layer answers one question.**

  | Layer | Question | What lives here |
  |---|---|---|
  | `bronze` | What did CBS deliver? | Raw data, as loaded |
  | `silver` | Is this data correct? | Cleaning rules, types, conformed fact and dimensions. Gold trusts silver and does not check again. |
  | `qa` | What did silver do, and does the data still match our assumptions? | Checks that **report**; they never change data |
  | `gold` | What does the analysis need to see? | Business logic only: grain, scope (sector level, period type), derived measures. No data-quality filters. |

- **Silver cleans; QA makes the cleaning visible.** Every rule in silver that drops or changes rows has a QA check that counts what it affected. Nothing is removed silently. A rule that does fire is a signal that something changed at CBS.
- **No hardcoded IDs for analysis choices.** Choices like the sector level are stored once, as named settings in `control`, not as magic numbers in the SQL.

## QA checks

Each check returns only failing rows, so an empty result means it passed. Full table, expected results and design choices: [docs/qa.md](docs/qa.md).

| Check | Purpose |
|---|---|
| `qa.bronze_nulls` | Empty keys and counts in the bronze fact: the drop reason for empty counts |
| `qa.bronze_negative_counts` | Bronze rows with a negative count: the rows silver drops |
| `qa.silver_row_counts` | Bronze vs silver fact rows: how many rows the silver rule dropped |
| `qa.silver_duplicate_facts` | Fact key combinations that occur more than once |
| `qa.silver_duplicate_dimensions` | Keys that occur more than once in a dimension |
| `qa.silver_orphaned_keys` | Fact codes with no row in their dimension: makes gold's inner joins safe |
| `qa.silver_sectors_without_level` | Sectors with no level in the level mapping |
| `qa.silver_dimension_meaning_drift` | Codes whose title changed since they were loaded: a code may mean something else now |
| `qa.silver_total_type` | The total type equals the sum of its two parts; gold relies on this |
| `qa.silver_complete_grid` | Monthly series with a missing month |
| `qa.silver_freshness_check` | Whether loads still run and the data keeps up with CBS |

Repo status: `negative_counts`, `row_counts` and `dimension_meaning_drift` still read the old bronze table name, and the type total check's query is in `sql/analysis/`. See the [roadmap](docs/roadmap.md).

## Setup

You need Git, Python 3 and PostgreSQL. Notes for when a step goes wrong (Postgres.app, VS Code, existing tables): [docs/setup.md](docs/setup.md).

0. **Clone the repo** to a folder that is **not** cloud-synced (iCloud Drive, OneDrive, Dropbox).

1. **Python environment**
   ```bash
   python3 -m venv .venv          # Windows: python -m venv .venv
   source .venv/bin/activate      # macOS/Linux
   .venv\Scripts\activate         # Windows
   pip install -r requirements.txt
   ```
   Packages needed: `cbsodata`, `pandas`, `sqlalchemy`, `psycopg[binary]`, `python-dotenv`.

2. **Connection settings**: copy `.env.example` to `.env` and fill in your values. `.env` is git-ignored, so it does not come along with a clone: recreate it on every computer.
   ```
   PGHOST=localhost
   PGPORT=5432
   PGDATABASE=bankruptcies
   PGUSER=postgres
   PGPASSWORD=changeme
   ```

3. **Database**: create the database while connected to the default `postgres` database, then connect to `bankruptcies` and create the schemas:
   ```sql
   CREATE DATABASE bankruptcies;   -- in the default postgres database

   -- from here on: connected to bankruptcies
   CREATE SCHEMA IF NOT EXISTS control;
   CREATE SCHEMA IF NOT EXISTS bronze;
   CREATE SCHEMA IF NOT EXISTS silver;
   CREATE SCHEMA IF NOT EXISTS gold;
   CREATE SCHEMA IF NOT EXISTS qa;
   CREATE SCHEMA IF NOT EXISTS analysis;
   ```

4. **Create the control objects** from `sql/control/`, in this order (the ingest reads and writes the first two tables, so they must exist before the first run, and the view needs its table):
   1. `load_periods.sql`: table `control.load_periods`, the status each period of each source table had when it was last loaded
   2. `load_runs.sql`: table `control.load_runs`, one row per run per source table
   3. `load_run_durations.sql`: view on `control.load_runs`
   4. `sector_levels.sql`: the sector-level mapping (needed by `silver.dim_sectors`, not by the ingest)
   5. `public_holidays.sql`: the public holiday rules (needed by `silver.dim_periods`, not by the ingest)
   6. `type_totals.sql`: which bankruptcy type is the total, per source table (needed by `silver.dim_typesofbankruptcies`)

5. **Run the ingest**: `python scripts/ingest.py`.

6. **Create the silver views** from `sql/silver/`. Silver reads `bronze.raw_82244eng_*` and joins `control.load_periods` on `table_loaded = '82244ENG'` as well as `period_key`: other source tables share the same period keys, so a join on `period_key` alone would return each period once per table. Then the QA views from `sql/qa/` and the gold view from `sql/gold/`.
   > **Not everything runs on a fresh database yet.** Three QA views read the old bronze name `bronze.raw_bankruptcies`. They fail until they are updated (see the [roadmap](docs/roadmap.md)).

7. **Optional: the analysis views** from `sql/analysis/` (see [findings](docs/findings.md)). Some read other analysis views, so run them in this order:
   - `zero_profile_per_sector_type` → `zero_profile_per_sector_level`
   - `session_day_factor_by_month` → `session_day_factor_by_year`, `session_day_rebuild_proportional` → `session_day_rebuild_proportional_summary`, and `session_day_rebuild_holidays` → `session_day_rebuild_holidays_summary`
   - `session_day_rebuild_2017_monthly_check` (reads `session_day_factor_by_month`; the check on 2017 sole proprietorships)
   - `session_day_effect_monthly` → `session_day_effect_by_year`, `session_day_effect_by_month`

   The other files (`session_day_effect_summary`, the two `total_type_*_check` files) read silver or bronze directly.

## Next steps

1. Bring the repo files in line with silver: repoint three QA views to the per-table bronze names, and add a check that every CBS period exists in `dim_periods`.
2. Rebuild v3: CBS's stated rule (Tuesdays + Wednesdays minus holidays, rescaled to the annual total), first as stated (v3a), then with an estimated Tuesday/Wednesday share per type only if v3a fails (v3b). Score every version (v1, v2, v3) against the decision rule set before the results. Only if v3 fails: v4 with effective session days. Then stop: what a calendar rule cannot explain is recorded as its limit.
3. Seasonality check, model settings in `control`, event thresholds and baselines on 2009–2021.
4. Gold feature view and model v1: the count model and a logistic comparator, walk-forward over development.

Full list: [docs/roadmap.md](docs/roadmap.md).

## Documentation

| File | Contents |
|---|---|
| [docs/data-source.md](docs/data-source.md) | The two CBS tables and the sector hierarchy |
| [docs/architecture.md](docs/architecture.md) | Schemas and project structure |
| [docs/load-logic.md](docs/load-logic.md) | Incremental load, control tables, lookups, load measurements |
| [docs/silver.md](docs/silver.md) | Fact and dimensions, the generated calendar, sector levels, type mapping |
| [docs/gold.md](docs/gold.md) | The gold view and its scope choices |
| [docs/qa.md](docs/qa.md) | All QA checks, their design choices and planned checks |
| [docs/findings.md](docs/findings.md) | Analysis results: zeros, type totals, the five-Tuesday effect, CBS's correction method (as confirmed by CBS) |
| [docs/model-spec.md](docs/model-spec.md) | The early warning model specification, committed before any model ran |
| [docs/roadmap.md](docs/roadmap.md) | Next steps, open roadmap items, known issues |
| [docs/setup.md](docs/setup.md) | Setup notes and troubleshooting |
| [CHANGELOG.md](CHANGELOG.md) | Dated history, newest first |
| [CLAUDE.md](CLAUDE.md) | Rules for AI assistants in this repo |
