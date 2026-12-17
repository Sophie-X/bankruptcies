# Changelog

How the project got to its current state, newest first. The [docs](docs/) describe the current state; results and their dates are in [findings](docs/findings.md).

## 2026-12-16

- **Analysis:** v3b weights calculated in the view. The Tuesday effect now comes from the same summary as the Wednesday effect (`analysis.session_day_wednesday_effect_summary`, Wednesdays held fixed) instead of the five-Tuesday summary, so both effects rest on the same 185 months. Wednesday weights: 0.0025 for companies and 0.123 for sole proprietorships (was about 0.003 and 0.13). Set before v3b was scored. See [findings](docs/findings.md#the-five-wednesday-effect).
- **Analysis:** rebuild v3b built: `analysis.session_day_rebuild_tue_wed_weighted` (working name `_factored`), and added to `analysis.session_day_rebuild_comparison` as `tue_wed_weighted`. Checked with the Wednesday weight at 1 (equals v3a) and at 0 (equals v2). Score: 91.2% (companies) and 93.1% (sole proprietorships) of months within 5%, the best version, but below the 95% in the decision rule. The rebuild stops. Table in [findings](docs/findings.md#rebuilding-cbss-correction), step 8.
- **Decision:** the fallback in the decision rule (CBS's national factor for every sector, set 2026-11-29) is not used. Reason: CBS's answer of 2026-12-09 that sectors can have different shares of bankruptcies on Tuesdays and Wednesdays. The model gets court days per month as an input and estimates the effect. This departs from the offset in `docs/model-spec.md`, which stays unchanged as the committed specification.
- **Analysis:** same-month check re-run on the new monthly view: +19.9% for companies (10 of 11 months higher) and +19.6% for sole proprietorships (11 of 11), almost unchanged. Table in [findings](docs/findings.md#the-five-tuesday-effect) updated.
- **Analysis:** margin each rebuild version would need for 95% of months: 5.8% (companies) and 6.0% (sole proprietorships) for v3b, against the 5% in the decision rule. The verdict does not change. See [findings](docs/findings.md#rebuilding-cbss-correction), step 8.
- **Analysis:** baseline `uncorrected` (predicted factor 1) added to `analysis.session_day_rebuild_comparison`: 27.5% (companies) and 20.6% (sole proprietorships) of months within 5%. Recalculated from the exported rows: all ten scores match.

## 2026-12-15

- **Plan:** v3b weights derived (Wednesday effect ÷ Tuesday effect per type, read from the effect summaries); view `analysis.session_day_rebuild_tue_wed_factored` in progress. v4 dropped: if v3b fails, the rebuild stops and the fallback applies (CBS's national factor for every sector). README brought up to date.
- **Analysis:** the five-Tuesday effect views renamed to `analysis.session_day_tuesday_effect_monthly` and `_summary`, to sit next to the Wednesday views. The yearly average now runs over all 12 months, with the Tuesday-holiday months filtered out at the end instead of before the average, so the yardstick no longer depends on each view's holiday filter. Partitions on `type_key`; the summary reads from the monthly view (resolves the known issue on the repeated logic). Result: +18.0% / +17.2% (was +17.9% / +17.1%), see [findings](docs/findings.md#the-five-tuesday-effect).
- **Analysis:** `analysis.session_day_effect_by_month` and `_by_year` renamed to `analysis.session_day_tuesday_effect_by_month` / `_by_year` and pointed at the new monthly view.
- **Analysis:** raw five-Wednesday effect measured (v3b step 1): `analysis.session_day_wednesday_effect_monthly` and `_summary`, same baseline, Tuesdays held fixed, months with a Tuesday or Wednesday holiday left out (185 per type). Result: no measurable Wednesday effect for either type, so v3b's Wednesday weight would be about 0 and v3b the same as v2. See [findings](docs/findings.md#the-five-wednesday-effect).

## 2026-12-14

- **Analysis:** rebuild v3a, CBS's stated rule (`analysis.session_day_rebuild_tue_wed` and `_summary`): v2 with Tuesdays + Wednesdays − holidays on those days as the divisor. Two summaries, kept as steps: `_summary` by `session_days_excl_holidays` and year, and `_summary_by_tuesdays` also by `tuesdays_excl_holidays` (a first version grouped on `tuesdays` including holidays, which put the two New Year's Day months in the wrong row). Result: months with 9 session days split on their Tuesday count (4 Tuesdays about +0.09, 5 Tuesdays about −0.06, every year, both types), so a Wednesday weighs much less than a Tuesday, and a Wednesday holiday hardly lowers CBS's factor; the company damping stays. Plan: v3b weighs Tuesdays and Wednesdays separately per type, instead of one share for both. Result in [findings](docs/findings.md#rebuilding-cbss-correction), step 8.
- **Analysis:** v1, v2 and v3a output CBS's factor and the predicted factor per type next to the difference. `analysis.session_day_rebuild_comparison` stacks the three versions in long format (version × type × month: CBS factor, predicted factor, `pct_diff` = (CBS − predicted) ÷ CBS, Tuesday and Wednesday holidays from `analysis.session_day_factor_by_month`), as input for the score view.
- **Analysis:** `analysis.session_day_rebuild_score` scores every version per type against the decision rule (median absolute `pct_diff`, share within 5%, bias, limits of agreement, months outside 5% and how many are holiday months). v1, v2 and v3a all fail part (b); v2 comes closest (90.7% / 92.6% within 5%, limits about ±6.5% / ±5.3%), v3a is the worst (about 70% within 5%). Table in [findings](docs/findings.md#rebuilding-cbss-correction), step 8. Closes step 2 of the "Now" list for these three versions.
- **Plan:** the refactor of v2's session-day rule into one column moved from the v3a step to the backlog as cleanup.
- **QA:** `qa.silver_dimension_meaning_drift`, `qa.bronze_negative_counts` and `qa.silver_row_counts` repointed from `bronze.raw_bankruptcies` to `bronze.raw_82244eng_facts`, like `qa.bronze_nulls`. No view reads the old bronze tables any more, so they can be dropped. Closes the first step of the "Now" list.
- **QA:** all QA views run on the new bronze names. `qa.silver_orphaned_keys` returns no rows on the generated calendar. Decided: no separate check that every CBS period exists in `dim_periods`; the orphaned key check already catches a CBS period with facts that the calendar does not generate, and a period without facts cannot lose bankruptcies. Removed from the roadmap.
- **Repo:** `CLAUDE.md` rule added: assistants save nothing in this folder except the documentation files; everything else goes to Notion. A stray `Claude outputs/` folder (test prompts for a blog headline, never committed) removed.
- **Docs:** [findings](docs/findings.md) and the [roadmap](docs/roadmap.md) brought in line with the weekday counts: references to `session_days` and `session_days_excl_holidays` replaced by `tuesdays`, `tuesday_holidays` and `tuesdays_excl_holidays`.

## 2026-12-11

- **Analysis:** the session-day views rebuilt on the weekday counts (option B): `session_day_factor_by_month` outputs `tuesdays`, `wednesdays`, `tuesday_holidays`, `wednesday_holidays`; v1 divides by `tuesdays`, v2 and the 2017 check by `tuesdays − tuesday_holidays`; the effect views filter on `tuesday_holidays = 0` and group on `tuesdays` (column names `_4_tuesdays` / `_5_tuesdays`). Confirmed: v1 and v2 summaries unchanged against [findings](docs/findings.md#rebuilding-cbss-correction) (34 and 41 rows); `qa.silver_freshness_check` returns `OK`. Closes the weekday-counts step of the "Now" list.
- **Checked:** `silver.dim_periods` weekday counts against an independent calendar calculation, all 323 rows equal; 6 to 10 Tuesdays + Wednesdays minus holidays per month; the 11 expected Wednesday holidays. See [silver](docs/silver.md#silverdim_periods).
- **Repo:** v1 rebuild files renamed after their views: `session_day_rebuild_proportional.sql` and `_summary.sql` (were `session_day_correction_rebuild_proportional*.sql`). Resolves the known issue on the v1 file names.
- **Plan:** `analysis.session_day_factor_by_month` will output the four weekday counts, and each rebuild version defines its own session days (option B in the [roadmap](docs/roadmap.md)), not one shared `session_days` column. Same principle as silver: calendar facts upstream, the session-day rule next to the version that uses it.
- **Silver:** `silver.dim_periods` has weekday counts: `tuesdays`, `wednesdays`, `tuesday_holidays`, `wednesday_holidays`, replacing `session_days`, `holidays` and `session_days_excl_holidays`. Which days count as session days moves downstream. A rename, so the view was dropped with `CASCADE`; gold is recreated, the session-day analysis views are still to update (see the [roadmap](docs/roadmap.md)).
- **Silver:** `is_total` added to `silver.dim_typesofbankruptcies`, from `control.type_totals` (LEFT JOIN on the key and `table_loaded = '82244ENG'`). A first version joined on the key only, which returned the shared parts twice and doubled gold.
- **Gold:** `gold.bankruptcies_monthly_sbi_1` carries the four weekday counts instead of `session_days` and `session_days_excl_holidays`, and drops the total type with `is_total IS NOT TRUE` instead of the code `'A047596'`, so an unmapped type stays visible. Confirmed: 8,988 rows. Resolves the known issue on the hardcoded type in gold.
- **Docs:** expected Wednesday holidays (11 dates, 2009–2027) and session days per month (6 to 10, not 8 to 10 as the roadmap said) from an independent calendar calculation, in [silver](docs/silver.md#silverdim_periods).
- **Plan:** rebuild v3 is now CBS's stated rule (Tuesdays + Wednesdays minus holidays; v3a as stated, v3b with an estimated Tuesday/Wednesday share per type if v3a fails). The effective-session-days plan (k and w) moves to v4, built only if v3 fails. Before v3: `dim_periods` gets weekday counts, `tuesdays`, `tuesday_holidays`, `wednesdays`, `wednesday_holidays`, replacing `session_days`, `holidays` and `session_days_excl_holidays`, because `session_days` no longer matches CBS's meaning of the term. Session-day rules move downstream. README gets a section on CBS's answer. See the [roadmap](docs/roadmap.md) and [findings](docs/findings.md#rebuilding-cbss-correction), step 8.
- **Docs:** CBS's answer on its session-day correction (received 2026-12-09) recorded in [findings](docs/findings.md#cbss-correction-method): Tuesdays and Wednesdays as session days, holidays not counted, a fixed multi-year average, only Tuesday/Wednesday bankruptcies scaled, a correction at year end to the annual total, per type; a revised method expected in 2027. Closes the "record CBS's answer" item. Roadmap: a decision added before v3 (score CBS's own rule first?), and two known issues for `83085ENG` (year-end revision of current-year months, method change in 2027).

## 2026-12-06

- **Docs:** the reasoning for v3 written out in [findings](docs/findings.md#rebuilding-cbss-correction) (step 8): the two explanations for the damping, why they are equivalent on Tuesday counts, why v3 uses k, and what v3a vs v3b tests. The roadmap entry points there.
- **Repo:** v2 rebuild files renamed after their views (schema prefix dropped): `session_day_rebuild_holidays.sql` and `_summary.sql`. The 2017 check renamed to `analysis.session_day_rebuild_2017_monthly_check` (file `session_day_rebuild_2017_monthly_check.sql`, was `2017_check.sql` with view `analysis.session_day_rebuild_2017_check`). Resolves the known issue on the schema prefix; the v1 file names are still open.
- **Plan:** rebuild v3 changed from damping with session days^β to effective session days (Tuesdays + k, and Tuesdays + w × other working days), with k and w derived from the raw five-Tuesday effect. One constant explains both the company damping and the partial holiday loss. Added: other working days and movable holidays in `dim_periods`, one scoring view for all versions, a per-sector check of the five-Tuesday effect, and a stop after v3 without waiting for CBS. See the [roadmap](docs/roadmap.md).
- **Analysis:** `session_days_excl_holidays` added to `analysis.session_day_factor_by_month` (after `session_days`). v1 unchanged.
- **Analysis:** session-day rebuild v2, holidays excluded (`analysis.session_day_rebuild_holidays` and its summary): v1's holiday outliers in the normal months are gone; the holiday months themselves are now overcorrected (a holiday counts as a partial lost sitting); company damping unchanged. Confirmed: 204 rows (17 years × 12 months), as v1. Result in [findings](docs/findings.md#rebuilding-cbss-correction). Closes step 3 of the "Now" list; v3 (damping per type) is next.
- **Analysis:** the 2017 outlier for sole proprietorships checked per month against 2016 and 2018 (`analysis.session_day_rebuild_2017_check`, file `2017_check.sql`): CBS corrects that type in 2017 about half as much as in other years, across the whole year, not one month. Decided: estimate β per year as well in v3. Result in [findings](docs/findings.md#rebuilding-cbss-correction).
- **QA:** `qa.silver_complete_grid` brought in line with the `dim_periods` rename: reads `period_start_date` and outputs `min_period_start_date` / `max_period_start_date`. Confirmed: no rows. No `is_published` filter is needed, because the span comes from the fact rows. Part of step 1 of the "Now" list; gold still to do.
- **Analysis:** `analysis.session_day_rebuild_proportional` no longer excludes the incomplete year by name (`'2026'`). It keeps the years with 12 months in `analysis.session_day_factor_by_month`, so it stays correct after 1 January 2027. Rebuilt with its summary; confirmed: years 2009–2025. This resolves the known issue and step 4 of the "Now" list. Summary unchanged against the v1 result (2009 companies, 4-Tuesday months: −0.035 to −0.003).
- **Silver:** `period_year` added to `silver.dim_periods` (integer, last column). `analysis.session_day_effect_monthly` reads it instead of extracting the year from the date.
- **QA:** `qa.bronze_nulls` repointed to `bronze.raw_82244eng_facts`. Three QA files still read the old bronze name.
- **Gold:** `gold.bankruptcies_monthly_sbi_1` brought in line with silver: `period_start_date` instead of `period_date`; added `period_end_date`, `period_year`, `session_days` and `session_days_excl_holidays`. File renamed from `sql/gold/bankruptcies_monthly.sql` to `sql/gold/bankruptcies_monthly_sbi_1.sql`, after the view. Confirmed: 8,988 rows. This closes step 1 of the "Now" list.
- **Checked:** the known issue "empty measure values are loaded as 0" does not hold. The ingest has no conversion on the measure, the metadata gives `Default: Missing` for empty cells, and bronze has no nulls, so every 0 is a real zero. Issue removed; result in [data source](docs/data-source.md).

## 2026-12-03

- **QA:** `qa.silver_freshness_check` fixed for the generated calendar. It read "the latest month CBS lists" as a `MAX` over `dim_periods`, which since 2026-12-02 returns the horizon (2027-12), so the check would have said the load was behind. Now the reference is filtered on `is_published`, the file reads `period_start_date`, and load runs are filtered on `82244ENG`. Confirmed: `OK`. This resolves the known issue on the unfiltered reference and step 1 of the "Now" list.
- **Analysis:** raw session-day effect measured: five vs four Tuesdays per type, with robustness per year (`analysis.session_day_effect_monthly`, `_summary`, `_by_year`). This answers step 7 of the "Now" list, the headline number for step 1's question.
- **Analysis:** same-month check, each calendar month compared only with itself (`analysis.session_day_effect_by_month`).
- Chart of the effect made from the month-level export for the LinkedIn post (kept with the post in Notion, not in the repo).

## 2026-12-02

- **Silver:** `silver.dim_periods` rebuilt on a generated calendar that runs into the future (to 31 December of the following year). Until then every row was a CBS period; now the view also holds unpublished periods up to the horizon. Added: `holidays`, `session_days_excl_holidays` and `is_published`. The rebuild kept the existing nine columns in place and added the two new ones at the end. Checked the same day against an independent calendar calculation (see [silver](docs/silver.md#silverdim_periods)).
- **Control:** `control.public_holidays` added (`sql/control/public_holidays.sql`): public holidays as six rules, not dates. Decided the same day: holidays as rules in `control`, and `dim_periods` on a generated calendar, with `session_days_excl_holidays` next to `session_days`.
- **Analysis:** session-day rebuild v1, proportional rule (`analysis.session_day_rebuild_proportional` and its summary): direction confirmed, companies damped more than sole proprietorships, outliers are holiday months.
- **Plan:** order of the next rebuild versions decided: holidays in the calendar first (done the same day), then v2 on `session_days_excl_holidays`, damping per type, counts next to factors, scoring against the decision rule.
- **Plan:** "Now" list set: open corrections to views that already exist, before new analysis builds on them.

## 2026-11-30

- **Repo:** `sql/qa/total_type.sql` removed (commit b73906a). The type total query is in `sql/analysis/total_type_noncorrected_check.sql`, as `analysis.silver_total_type_noncorrected_check`.

## 2026-11-29

- **Silver:** `dim_periods` column `period_date` renamed to `period_start_date`. A rename needs `DROP VIEW … CASCADE`, so every view that reads `period_date` (gold, QA, analysis) has to be updated and rerun. Added: `period_end_date`, and court session days as the Tuesday count (`session_days`). This completes step 2 of the next steps (session days in `dim_periods`).
- **Analysis:** CBS's session-day correction method checked: not published. Question sent to CBS Infoservice (see [findings](docs/findings.md#cbss-correction-method)).
- **Analysis:** decision rule for the rebuild set before the results (Bland–Altman; 2% median, 95% of months within 5%).

## 2026-11-26

- **Analysis:** `83085ENG` total checked with data: `T001243` is the total, within ±1 rounding.
- **Analysis:** first comparison of `83085ENG` with `82244ENG`: every year matches exactly.

## 2026-11-22

- **Silver and gold** repointed to the per-table bronze names (`bronze.raw_82244eng_*`). Checked on a fresh database: `gold.bankruptcies_monthly_sbi_1` returns 8,988 rows = 214 months × 21 sections × 2 types. QA still reads the old names.
- **Silver:** the period join in `silver.dim_periods` fixed: it joins `control.load_periods` on the key and `table_loaded = '82244ENG'`. Before this, once `83085ENG` was loaded, every shared period would have appeared twice.
- **Infrastructure:** the pipeline rebuilt on a fresh database on a new computer (load figures in [load logic](docs/load-logic.md)).
- **Control:** `control.type_totals` added: which type is the total, per source table. Silver and gold do not read it yet.
- **Plan:** "Next up" a/b/c set. Progress on the multi-table work: the period join done, silver and gold repointed; QA still open.

## 2026-11-20

- **Ingest:** loops over a list of CBS tables (`TABLE_IDS`), with bronze names and control rows per table; `83085ENG` (session-day-corrected) added. Before this the ingest was built around one table (`TABLE_ID`, with lookups in `bronze.raw_<dimension>`), so a second table's `Periods` would have overwritten `raw_periods`.
  - *Decided the same day:* `83085ENG` (the English version, matching `82244ENG`) goes through the same `scripts/ingest.py`, with the same method: facts incremental, lookups reloaded in full, QA on both. The ingest stays in Python: `TABLE_ID` becomes a list `TABLE_IDS` at the top of the script and `main` loops over it; the functions take the table id as a parameter, and bronze table names are built from it (lowercase). Each table gets its own transaction and run log row. Both control tables record the source table in `table_loaded`; in `control.load_periods` it is part of the primary key.
  - *As built:* both tables were added in one go instead of `82244ENG` first. Behaviour differs from the plan on one point: the plan was that a failed table is logged and makes the run end with an error; as built, a failing table stops the run and is not logged yet.
  - `control.load_periods` was emptied so both tables got a fresh full load into their new bronze names; `control.load_runs` kept its history (old rows set to `82244ENG`).
  - Silver, QA and gold still read the old single-table bronze names after this change.

## 2026-11-19

- **Model:** second, independent review of the specification (as a senior data scientist); all points adopted. It tightened the evaluation: scores for the start of a rise, not only per window; no model choice made on data it is then scored on; tests that fit nested models and correlated sectors.
- **Model:** specification committed before any model runs ([97286d1](https://github.com/Sophie-X/bankruptcies/commit/97286d1)).

## 2026-11-18

- **QA:** `qa.silver_freshness_check` added (reads silver and `control.load_runs`).
- **QA:** the type total check moved from `analysis` to QA as `qa.silver_total_type` (file `sql/qa/total_type.sql`): it started as a one-off question, but gold drops the total type on the strength of its answer, so it has to keep passing after every load. It first read gold at section level and months; once gold dropped the total, it was pointed at `silver.fact_bankruptcies`. The old `analysis.total_type` was dropped by hand.
- **QA:** `qa.silver_complete_grid` added: every sector × type series has every month.
- **Analysis:** the zero profiles and the type total answered the open data questions before modelling (see [findings](docs/findings.md)).
- **Gold:** decided to keep the two type parts and drop the total.
- **Gold / model:** decided to keep *SIC unknown*, in gold and in the model.
- **Model:** question defined. First review against the original intentions, an analyst's needs and academic standards: test period moved to 2022, analysis phase restored, evaluation extended.

## 2026-11-17

- **QA:** `qa.silver_dimension_meaning_drift` added (reads the bronze fact and the silver dimensions). `qa.silver_orphaned_keys` added: the key-matching check (fact keys vs dimensions), reads only silver.
- **QA:** the null check reads bronze, because the silver fact drops rows with an empty count, so a null check on silver could never fail for the measure.
- **QA:** the drift check compares with `IS DISTINCT FROM`, so an empty title on either side counts as a change.
- **QA:** renamed to follow the naming rule (prefix = layer read): `qa.silver_nulls` → `qa.bronze_nulls`, `qa.silver_duplicates` → `qa.silver_duplicate_facts`. `CREATE OR REPLACE` does not remove a view under its old name, so the old two were dropped in the database by hand.
- **Silver:** `dim_periods` got `period_title` for the drift check, as the last column because of the view rule (columns can only be added at the end).
- **Check:** whether CBS has announced an SBI 2025 bankruptcies table: none (see [known issues](docs/roadmap.md#known-issues--to-check)).

## 2026-11-13

- **QA** updated for the fact/dimension split: `qa.silver_nulls` and `qa.silver_duplicates` read `silver.fact_bankruptcies`; `qa.silver_row_counts` compares bronze with that fact; `qa.bronze_negative_counts` reads bronze; `qa.silver_sectors_without_level` and `qa.silver_duplicate_dimensions` read the dimensions.

## 2026-11-06

- First ingest run: 301 periods new, 3 provisional, 335,916 rows.
- First plan for revisions: keep dated snapshots of every download (replaced by the plan to save provisional figures as they arrive; see the [model spec](docs/model-spec.md#design-choices)).

## 2026-11-05

- Project started as a descriptive question: which sectors' bankruptcy trends broke at the same time, and which move together? (See the [model spec](docs/model-spec.md#where-this-came-from).)

## Finished roadmap items

In the order they were done. Items with a date are also listed under that date above.

- [x] Explore CBS metadata and data
- [x] Load lookups to bronze (SCD Type 1)
- [x] Incremental fact load with control table
- [x] First silver view: `bankruptcies_monthly`
- [x] Silver joins on codes instead of titles
- [x] Remove the sector-level filter from silver (all levels kept)
- [x] QA views: nulls, duplicates, row counts
- [x] Move the ingest from the notebook to `scripts/ingest.py`
- [x] Run log: `control.load_runs` (one row per run: start, stop, full/incremental, periods loaded, rows written) and the view `control.load_run_durations`, written by `ingest.py` in the same transaction as the facts
- [x] Publish to public Git repository (pre-gold version)
- [x] Split silver into fact + dimensions, with the sector level in the sector dimension and the level mapping in `control`
- [x] Lookups keep integer types (`convert_dtypes`), so `parentid` is `bigint` instead of float
- [x] Point the QA views at the new silver fact
- [x] QA on the dimensions: sectors without a level, duplicate keys
- [x] Silver fact drops impossible values (`bankruptcies >= 0`)
- [x] Gold: first view, `gold.bankruptcies_monthly_sbi_1` (monthly, SIC sections), on the silver fact and dimensions
- [x] QA: key-matching check (fact keys vs dimensions), `qa.silver_orphaned_keys`
- [x] QA: `qa.bronze_negative_counts` reads bronze, so it shows the negatives the silver rule drops
- [x] QA: drop-reason check for nulls in the measure (`qa.bronze_nulls` reads bronze)
- [x] QA: rename views to the layer they read (`qa.bronze_nulls`, `qa.silver_duplicate_facts`)
- [x] QA: code meaning drift check, `qa.silver_dimension_meaning_drift` (titles at load time in bronze vs current dimension titles); `dim_periods` got `period_title` for it
- [x] QA: freshness check (main guard for the SBI 2025 transition), `qa.silver_freshness_check`
- [x] QA: type total check moved from `analysis` to `qa` (`qa.silver_total_type`)
- [x] QA: complete monthly grid, `qa.silver_complete_grid`
- [x] Before the model: check whether CBS has announced an SBI 2025 bankruptcies table (none as of 2026-11-17)
- [x] Define the model question (2026-11-18)
- [x] Review the definition against the original intentions, an analyst's needs and academic standards (2026-11-18): test period moved to 2022, analysis phase restored, evaluation extended
- [x] Second, independent review of the specification (2026-11-19): all points adopted
- [x] Commit the specification before running any model (2026-11-19)
- [x] Ingest: loop over a list of CBS tables (`TABLE_IDS`) in `scripts/ingest.py`, one transaction and run log row per table; add `83085ENG` (2026-11-20)
- [x] Mapping table `control.type_totals` (2026-11-22)
- [x] Repoint silver and gold to the new bronze names (2026-11-22)
- [x] `dim_periods`: period end date and court session days as the Tuesday count (2026-11-29)
- [x] Rebuild v1 of CBS's session-day correction, proportional rule (2026-12-02): direction confirmed, companies damped more than sole proprietorships, outliers are holiday months
- [x] `dim_periods` on a generated calendar that runs into the future, `control.public_holidays` (six rules), `holidays`, `session_days_excl_holidays` and `is_published` (2026-12-02)
- [x] Freshness check: filter `dim_periods` on `is_published` (2026-12-03)
- [x] Analysis: raw session-day effect, five vs four Tuesdays per type, with robustness per year (`analysis.session_day_effect_*`, 2026-12-03)
- [x] Analysis: same-month check, each calendar month compared only with itself (`analysis.session_day_effect_by_month`, 2026-12-03)
- [x] Gold file name got its `.sql` extension (`sql/gold/bankruptcies_monthly.sql`)
- [x] QA repointed to the per-table bronze fact `bronze.raw_82244eng_facts` (2026-12-14)
