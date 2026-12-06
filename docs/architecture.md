# Architecture

The diagram is in the [README](../README.md#architecture). This page lists the schemas and the files.

## Schemas

| Schema | Contents |
|---|---|
| `control` | Load bookkeeping (`load_periods`, `load_runs`, view `load_run_durations`) and analysis settings: the sector-level mapping `sector_levels`, the public holiday rules `public_holidays` and the type mapping `type_totals` |
| `bronze` | Raw data from CBS: facts in `raw_<table id>_facts`, lookups in `raw_<table id>_<cbs dimension name>` (all lower case, e.g. `raw_82244eng_periods`), column names lower-cased, column types picked by pandas (see [lookups](load-logic.md#lookups-scd-type-1)). The table id is in the name because both tables have dimensions with the same name (`Periods`, `TypeOfBankruptcy`) |
| `silver` | Cleaned, typed and conformed views (fact + dimensions), all sector levels and period types |
| `gold` | Analysis-ready views, one sector level and one period type at a time |
| `qa` | Data-quality checks on silver; reconciliation checks also read bronze |
| `analysis` | Exploratory views that answer one-off questions about the data before modelling. Not part of the pipeline: nothing downstream reads them |

## Project structure

```
bankruptcies/
├── notebooks/
│   └── 01_ingest.ipynb        # exploration (first ingest prototype)
├── scripts/
│   └── ingest.py              # scripted ingest: lookups + incremental fact load + run log
├── sql/
│   ├── control/
│   │   ├── load_periods.sql       # control.load_periods (status per source table and period at last load)
│   │   ├── load_runs.sql          # control.load_runs (run log, one row per run per source table)
│   │   ├── load_run_durations.sql # control.load_run_durations
│   │   ├── sector_levels.sql      # control.sector_levels (level mapping)
│   │   ├── public_holidays.sql    # control.public_holidays (holiday rules, read by silver.dim_periods)
│   │   └── type_totals.sql        # control.type_totals (which type is the total, per source table)
│   ├── silver/
│   │   ├── fact_bankruptcies.sql        # silver.fact_bankruptcies
│   │   ├── dim_periods.sql              # silver.dim_periods
│   │   ├── dim_sectors.sql              # silver.dim_sectors
│   │   └── dim_typesofbankruptcies.sql  # silver.dim_typesofbankruptcies
│   ├── gold/
│   │   └── bankruptcies_monthly_sbi_1.sql  # gold.bankruptcies_monthly_sbi_1
│   ├── qa/
│   │   ├── nulls.sql              # qa.bronze_nulls
│   │   ├── duplicate_facts.sql    # qa.silver_duplicate_facts
│   │   ├── row_counts.sql         # qa.silver_row_counts
│   │   ├── negative_counts.sql    # qa.bronze_negative_counts
│   │   ├── orphaned_keys.sql      # qa.silver_orphaned_keys
│   │   ├── freshness_check.sql    # qa.silver_freshness_check
│   │   ├── complete_grid.sql      # qa.silver_complete_grid
│   │   ├── dimension_meaning_drift.sql  # qa.silver_dimension_meaning_drift
│   │   ├── sectors_without_level.sql  # qa.silver_sectors_without_level
│   │   └── duplicate_dimensions.sql   # qa.silver_duplicate_dimensions
│   └── analysis/                  # questions answered before modelling (see docs/findings.md)
│       ├── zero_profile_per_sector_type.sql   # analysis.zero_profile_per_sector_type
│       ├── zero_profile_per_sector_level.sql  # analysis.zero_profile_per_sector_level (reads the view above)
│       ├── total_type_noncorrected_check.sql  # analysis.silver_total_type_noncorrected_check (the type total check, see docs/qa.md)
│       ├── total_type_corrected_check.sql     # analysis.total_type_corrected_check
│       ├── session_day_factor_by_month.sql    # analysis.session_day_factor_by_month (CBS factor per month and type)
│       ├── session_day_factor_by_year.sql     # analysis.session_day_factor_by_year
│       ├── session_day_correction_rebuild_proportional.sql          # analysis.session_day_rebuild_proportional (rebuild v1)
│       ├── session_day_correction_rebuild_proportional_summary.sql  # analysis.session_day_rebuild_proportional_summary
│       ├── session_day_rebuild_holidays.sql          # analysis.session_day_rebuild_holidays (rebuild v2, holidays excluded)
│       ├── session_day_rebuild_holidays_summary.sql  # analysis.session_day_rebuild_holidays_summary
│       ├── session_day_rebuild_2017_monthly_check.sql  # analysis.session_day_rebuild_2017_monthly_check (2017 sole proprietorships vs 2016 and 2018)
│       ├── session_day_effect_monthly.sql     # analysis.session_day_effect_monthly (each month vs its year's average month)
│       ├── session_day_effect_summary.sql     # analysis.session_day_effect_summary (five vs four Tuesdays, per type)
│       ├── session_day_effect_by_year.sql     # analysis.session_day_effect_by_year (robustness per year)
│       └── session_day_effect_by_month.sql    # analysis.session_day_effect_by_month (same calendar month only: five vs four Tuesdays)
├── docs/                      # documentation (see the list in the README)
├── .env.example               # connection settings template
├── requirements.txt
├── CHANGELOG.md               # dated history of the project
├── CLAUDE.md                  # rules for AI assistants working in this repo
└── README.md
```
