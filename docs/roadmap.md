# Roadmap and known issues

What is open, in order. Finished work is in the [changelog](../CHANGELOG.md); results are in [findings](findings.md).

## Next steps

### Now: bring existing views in line with silver

`dim_periods` is built on a generated calendar and has a renamed column (`period_start_date`), and bronze has per-table names (see [silver](silver.md#silverdim_periods)). These views have to follow before new analysis builds on them, in this order:

1. **Repo files still on `period_date`** (now `period_start_date`): `sql/gold/bankruptcies_monthly.sql`, `sql/qa/complete_grid.sql`. Check whether these views exist in the database in their current form (a `DROP … CASCADE` after the rename would have dropped them) and bring the files in line. Done when gold returns 8,988 rows and every QA view runs.
2. **QA views on the old bronze name** `bronze.raw_bankruptcies`: `qa.silver_dimension_meaning_drift`, `qa.bronze_negative_counts`, `qa.bronze_nulls`, `qa.silver_row_counts`. Repoint them to the per-table bronze names (this is part of step c below).
3. **New QA check:** every period CBS publishes exists in `dim_periods` (catches a key in the wrong format or a period type that isn't generated). Expected: no rows.
4. **`analysis.session_day_rebuild_proportional`** excludes the incomplete year with a hardcoded `'2026'` (see [known issues](#known-issues--to-check)). Derive complete years (years with 12 published months) before 1 January 2027, or 2026 enters the rebuild as a complete year it isn't. Fix this before step 5 copies the view.
5. **Rebuild v2 on holidays:** the same rebuild as v1, as a separate view (and summary), on `session_days_excl_holidays` instead of `session_days`. Expected: the holiday outliers of v1 disappear (2012, 2013, 2015, 2017, 2018, 2020, 2021, 2023). Then v3 (damping β per type), counts next to factors, and each version scored against the decision rule (see step a below).

### Next up

- **a. Session-day correction: finish the rebuild** (method and v1 result in [findings](findings.md#rebuilding-cbss-correction)). In this order: (1) the same rebuild on `session_days_excl_holidays` as a separate view; holidays come first because they distort the standard session days and would contaminate the β estimate; (2) damping per type: divide by session days^β instead of session days, β per type tested over a range (e.g. 0.5–1.2), separate view; (3) compare counts as well as factors (predicted count = uncorrected × predicted factor), to separate rounding from method; (4) score each version against the decision rule. Every version stays a view of its own, with the same summary, so the steps can be compared side by side.
  - Also open: compare v1's implied session days per type with the raw five-Tuesday effect, which is almost the same for both types (see [findings](findings.md#the-five-tuesday-effect)).
  - Recreate the comparison of the two CBS tables (`sql/analysis/83085_vs_x_comparison.sql`, never committed). Its monthly part continues in `analysis.session_day_factor_by_month`, which already uses both parts and shows `session_days`; the annual check (every year equal) has no file now.
  - Also open, in the comparison of the two CBS tables: use both parts (`A028820` + `A047597`), the level 0 row from the sector level mapping instead of the code `T001081`, a join that shows periods that exist in only one table, and per month the difference, ratio and `dim_periods.session_days` (see [findings](findings.md#the-two-cbs-tables-side-by-side)).
  - Record CBS Infoservice's answer on its correction method in [findings](findings.md#cbss-correction-method).
- **b. Use the type mapping in silver and gold.** `silver.dim_typesofbankruptcies` gets `is_total` from `control.type_totals` (LEFT JOIN on the type code and `table_loaded`, so no type drops out of the dimension), and gold filters on it instead of `'A047596'`. Decide what an unmapped type (`is_total` NULL) does in gold: `NOT is_total` drops it silently. Done when gold still returns 8,988 rows and no type code is left in silver or gold.
- **c. QA:** repoint the QA views to the new bronze names; generalise `qa.silver_total_type` to "total = sum of the non-total types, per source table", reading `control.type_totals`; add a check for types without a mapping (like `qa.silver_sectors_without_level`).

### Then

1. **Multi-table bronze, the rest.** Still to do: (b) point QA at the new bronze names and filter the control tables on `table_loaded`; check that the `82244ENG` figures come out unchanged (row counts, sum of the measure); (c) drop the old bronze tables; (d) build the `83085ENG` silver views. For the comparison, the `83085ENG` type matching `sbi_0` is not its total (`T001243` also includes natural persons without a sole proprietorship, `A041718`) but `A028820` + `A047597`, the same two parts gold uses.
2. **`dim_periods`:** the QA check that every CBS period exists in `dim_periods`, and the other derived date attributes in the backlog (see [silver](silver.md#silverdim_periods)).
3. **Analysis: seasonality,** on 2009–2021 only. After the session-day correction, is there still a month-of-year pattern?
4. **Model settings in `control`:** see the list under [Design choices → Settings, not constants](model-spec.md#design-choices).
5. **Analysis: event share and baselines.** With the draft thresholds, what share of sector windows in 2009–2021 is an event, per level and per sector? Adjust 1.25 and 3 until it is around 10–15%, then freeze them. Then score the three baselines on development: this sets the bar before any model is built.
6. **Gold feature view (v1).** One row per sector × decision month. History as ratios to the normal, plus the parts of the offset (session days in the window, normal rate). Every column is known at the decision moment; the target window is the only column that looks forward, so checking for leakage means checking that no other column looks past *t*. Lags are built in SQL. A complete grid is guarded by `qa.silver_complete_grid`.
7. **Model v1 in Python:** baselines first, then the count model and the logistic comparator, walk-forward over development, scored as in [Evaluation](model-spec.md#evaluation).
8. **Phase 1 in Python:** changepoints, break dates, clustering, lead/lag. The known-events check runs on all data; the selection of leading sectors runs inside the walk-forward.
9. **v1b:** v1 + leading sectors; compare with v1.
10. **v2:** load the indicator tables and the sector mapping in `control`; compare with the better of v1 and v1b.
11. **Parent section, then finer levels.**
12. **Optional: national long history** (the 2008 test).

## Roadmap

Open items. Finished items are in the [changelog](../CHANGELOG.md).

- [ ] QA: root title drift check (`control.sector_levels` stored title vs current CBS title)
- [ ] Remaining QA checks (see [planned checks](qa.md#planned-checks))
- [ ] Analysis: do five-Tuesday months have more bankruptcies? Check the Tuesday count against CBS's own correction (`83085NED` vs silver `sbi_0`). Is there seasonality after that correction (2009–2021 only)? (Rebuild v1 and the raw effect are done, see [findings](findings.md#court-session-days).)
  - [ ] Rebuild v2 on `session_days_excl_holidays`; v3 with damping (β) per type; compare counts as well as factors; score each version against the decision rule
- [ ] Repoint QA to the new bronze names (`raw_82244eng_*`), filter the control tables on `table_loaded`, drop the old bronze tables (silver and gold already read the new names)
- [ ] Silver views for `83085ENG`
- [ ] Type dimension: `is_total` flag from the hand-made mapping `control.type_totals`, a QA check for unmapped types, and `qa.silver_total_type` generalised to total = sum of non-total types per source table (the mapping table exists; silver, gold and QA still to do)
- [ ] `dim_periods`: other derived date attributes
- [ ] QA check that every CBS period exists in `dim_periods`
- [ ] Model settings in `control` (see [Design choices → Settings, not constants](model-spec.md#design-choices))
- [ ] Analysis: event share per level and sector on 2009–2021; freeze the thresholds; score the three baselines on development
- [ ] Gold feature view (v1): history as ratios to the normal + the parts of the offset, one row per sector × decision month, all levels in one view
- [ ] Model v1 in Python: baselines first, then the count model (normal in the offset, dispersion per size group) and the logistic comparator, walk-forward over development
- [ ] Evaluation: episodes and lead time, AUROC (within sector and pooled), precision–recall, Brier score and calibration, log score and range coverage, Clark–West test in development, block-bootstrap intervals on the test period, robustness checks
- [ ] Phase 1 in Python: changepoints, break dates, clustering, lead/lag (known-events check on all data; leading sectors selected inside the walk-forward, with a false discovery rate correction)
- [ ] v1b: v1 + leading sectors; compare with v1
- [ ] v2: load the indicator tables (producer confidence, business survey) + sector mapping in `control`; compare with the better of v1 and v1b
- [ ] Parent section column (for pooled models and for indicators at finer levels)
- [ ] Test the model at finer sector levels
- [ ] Save provisional figures as they arrive (a record of revisions; a cleaner live test)
- [ ] Later: store each month's predictions and score them when the figures arrive (live test)
- [ ] Later: rates per 100,000 businesses (number of businesses per sector) and company size
- [ ] Optional: national long history (`83085NED`, from 1981) to test against 2008
- [ ] Write the related-work section
- [ ] Schema-change guard (row-count check)
- [ ] Put the DDL for the schemas and the control table in `sql/`
- [ ] Rebuild script: drop and recreate all views in dependency order (silver → gold → qa) in one transaction, so a column change in a silver view (rename, type, removal) doesn't mean re-running files by hand
- [ ] Fetch codes directly from the CBS OData `TypedDataSet` endpoint instead of `cbsodata.get_data`
  - *Why:* the CBS API stores and returns codes, but `cbsodata` replaces them with titles. The ingest restores the codes at load time (`add_keys`: title → key via the lookups from the same run). This is not a transformation but undoing one, and it cannot move to silver: a title join against the current lookups would drop rows whenever CBS rewords a title, because final periods are never reloaded.
  - *Benefit:* bronze becomes truly raw (codes as CBS stores them), `add_keys` disappears, and Python only fetches and loads.
  - *To check first:* the endpoint returns data in pages, so the fetch has to follow the next-page links that `cbsodata` currently handles.
- [ ] Refinement: log failed runs in `control.load_runs` as well
  - *Why:* the run row is inserted at the end of a successful run, inside the facts transaction. A run that crashes rolls back and leaves no trace.
  - *How:* split the logging into `start_run()` (inserts a row with `status = 'running'` and returns the `run_id`, in its own transaction) and `finish_run(run_id, ...)` (updates that row with the stop time, counts and `status = 'success'`). A crashed run stays on `'running'`.
  - *Table changes:* add a `status` column (with a `CHECK` on the allowed values) and allow `stopped_at` to be null.
  - *With several tables:* a failing table also stops the tables after it in the list. Once failures are logged, the loop can catch the error per table, log it, carry on with the next table, and end the run with an error at the end.

## Known issues / to check

- **SBI 2025 transition (2026–2029).** CBS is replacing SBI 2008 with SBI 2025 (aligned with the European NACE Rev. 2.1) and moves its statistics over in phases between 2026 and 2029, using both classifications in the meantime ([CBS](https://www.cbs.nl/en-gb/faq/sbi/until-when-will-sbi-2008-remain-in-use-)). Consequences for this project:
  - **Likely failure: the table stops, codes are not reused.** CBS usually publishes a new table for a new classification. `82244ENG` would then stop receiving new periods and a new table would continue under different codes. The freshness check is what notices this.
  - **Finer levels are hit hardest.** NACE Rev. 2.1 splits, merges and moves branches mostly at the 2- and 3-digit levels; the sections change less. The levels to be tested later are the ones with the least stable history.
  - **The mapping is not one-to-one.** CBS publishes a conversion table (*schakelschema SBI 2008–2025*). Where a branch is split, its historical counts cannot be divided over the new branches, so a long series across the switch may not be possible at 3-digit level. At section level it is much easier.
  - **For the model:** train on SBI 2008 history at section level; treat finer levels as an experiment on a series that may end.
  - **Checked 2026-11-17: no announcement.** The CBS news release of 12 Nov 2026 (October figures) still lists `82244NED` as its source and says nothing about SBI 2025. Bankruptcies are not in the CBS overview of which statistics switch in which year ([overzicht overgang statistieken](https://www.cbs.nl/-/media/_pdf/2024/35/overzicht-overgang-statistieken-sbi2025.pdf)); that list covers surveys, and this table is not a survey. KVK's business register switched to SBI 2025 in September 2025, so a switch for this table could come without a long lead time. The freshness check stays the guard. Re-check the monthly news release from time to time.
  - **Publication lag (for the freshness threshold):** October 2026 figures were published on 12 November 2026, so monthly figures appear roughly two weeks after the month ends. Used for the thresholds in `qa.silver_freshness_check`.

- **Empty measure values are loaded as 0, not null.** Some CBS values are empty, but they arrive in Postgres as 0. This mixes "unknown / not published" with "zero bankruptcies", and it is a transformation in Python, against the design principles. To check: where the 0 comes from (`fillna`, `astype(int)` or the insert), and what CBS shows for those cells. Fix: drop the conversion, store the column as nullable in bronze, and decide in silver or gold how to treat nulls.
- **`analysis.session_day_rebuild_proportional` excludes the incomplete year with a hardcoded `'2026'`.** From 1 January 2027 it would include the incomplete 2027 and give it wrong standard session days, without an error. Derive complete years instead (e.g. years with 12 months).
- **`analysis.session_day_effect_by_month` reads the month of the year from the key text** (`RIGHT(period_key, 2)`). It works for `YYYYMMnn` keys but depends on the key format. Once `dim_periods` has `month_of_year` (backlog under [`silver.dim_periods`](silver.md#silverdim_periods)), read it from there.
- **`analysis.session_day_effect_summary` repeats the logic of `analysis.session_day_effect_monthly`** instead of reading from it. A change to one (e.g. the filters) would not reach the other. Fix: let the summary select from the monthly view. Both also exclude the total type with the code `'A047596'`, like gold; this goes with step b (`is_total`).
- **The type total check has no file in `sql/qa`.** Its query is in `sql/analysis/total_type_noncorrected_check.sql`, which creates `analysis.silver_total_type_noncorrected_check`. Gold relies on this check, so it belongs in QA (see [QA vs analysis](qa.md#notes)).
- `silver.fact_bankruptcies.bankruptcies` is not cast. Its type is whatever pandas chose for the bronze column. Cast it to integer in silver so gold and QA do not each have to.
- **SIC unknown:** group 4 (*SIC unknown*) sits under the 1st-digit root, so it counts as part of the section level and is in `gold.bankruptcies_monthly_sbi_1` (21 sectors, confirmed 2026-11-13). It stays in, in gold and in the model (see [findings](findings.md#where-are-the-zeros)).
- **Gold excludes the total type by hardcoded code `'A047596'`.** The mapping table `control.type_totals` exists; until silver and gold read it, the code stays in gold. Move the meaning into the type dimension (see the [gold view notes](gold.md)). `qa.silver_total_type` hardcodes the same three codes; it should read the same flag or mapping once that exists.
- The gold file name (`sql/gold/bankruptcies_monthly.sql`) differs from the view it creates (`gold.bankruptcies_monthly_sbi_1`).
- An early run created a stray `qa` schema in the default `postgres` database. Drop it there (connected to `postgres`, not `bankruptcies`).
- In the notebook, the lookup-load cell uses `engine` before the *Connect to PostgreSQL* cell defines it. A clean run from top to bottom fails. (The notebook is exploration only; the ingest runs from `scripts/ingest.py`.)
