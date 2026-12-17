# Roadmap and known issues

What is open, in order. Finished work is in the [changelog](../CHANGELOG.md); results are in [findings](findings.md).

## Next steps

### Now: finish the session-day rebuild

Built on the weekday counts in `dim_periods` (see [silver](silver.md#silverdim_periods)). In this order:

1. **Rebuild v3: CBS's stated rule.** The first version that follows a method CBS has confirmed, rather than a guess (reasoning in [findings](findings.md#rebuilding-cbss-correction), step 8). Session days = Tuesdays + Wednesdays, minus the holidays on those days. Pace, standard session days and predicted factor as in v2, per type, complete years only. For complete years CBS's fixed average cancels against the year-end correction, so it is not needed.
   - **v3a:** every bankruptcy treated as pronounced on a Tuesday or Wednesday: CBS's rule as stated. Built: `analysis.session_day_rebuild_tue_wed` and two summaries (by session days, then also by Tuesday sittings). Result in [findings](findings.md#rebuilding-cbss-correction), step 8: with the same number of session days, 4-Tuesday months and 5-Tuesday months fall on opposite sides of zero, so a Wednesday weighs much less than a Tuesday. Fails the decision rule (step 2): about 70% of months within 5%, the worst of the three scored versions.
   - **v3b, built and scored (fails):** CBS scales only the bankruptcies on Tuesdays and Wednesdays and does not publish their share. v3a shows that one share for both days is not enough: Tuesdays and Wednesdays get a weight each, per type. Derived from the uncorrected data, never fitted to CBS's factors, so the prediction stays independent of CBS. Steps:
     1. **Raw five-Wednesday effect:** in the uncorrected figures, per type, months with 5 vs 4 Wednesday sittings, with the Tuesday sittings held fixed and holiday months left out (Tuesday and Wednesday counts move together, so without holding Tuesdays fixed this measures the Tuesday effect again). Built: `analysis.session_day_wednesday_effect_monthly` and `_summary`. Result in [findings](findings.md#the-five-wednesday-effect): no measurable Wednesday effect for either type (within about 1.3 standard errors of zero, signs flip between the Tuesday groups). Too few months for a per-year check.
     2. **Weights per type: derived** (in [findings](findings.md#the-five-wednesday-effect)): Wednesday weight = five-Wednesday effect ÷ five-Tuesday effect, both read from `analysis.session_day_wednesday_effect_summary` in the view, not typed in (about 0.003 companies, 0.12 sole proprietorships). Original plan: turn the five-Tuesday and five-Wednesday effects into a weight for a Tuesday and for a Wednesday sitting, the way k is derived in [findings](findings.md#rebuilding-cbss-correction), step 9. Write the derivation in findings before building the view.
     3. **The v3b view:** built as `analysis.session_day_rebuild_tue_wed_weighted`: v3a with weighted session days (Tuesday sittings + weight × Wednesday sittings) instead of the plain sum, per type. With a weight of 1 it reproduces v3a, with 0 v2.
     4. **Score:** best of the four versions, but 91.2% (companies) and 93.1% (sole proprietorships) of months within 5%, where 95% is needed. Results in [findings](findings.md#rebuilding-cbss-correction), step 8.
   - **Assumption, to record:** CBS does not say how the year-end correction spreads the difference over the months. v3 spreads it pro rata, as v1 and v2 do.
2. **One scoring view for all versions (v1, v2, v3a, v3b):** stacked with a `version` column, long format (version × type × month). Per month `pct_diff` = (CBS factor − predicted) ÷ CBS factor; per version and type the median absolute `pct_diff` (≤ 2%), the share of months within 5% (≥ 95%), bias and limits of agreement (bias ± 1.96 × SD), plus the list of months outside 5% to explain. Built: `analysis.session_day_rebuild_comparison` and `analysis.session_day_rebuild_score`; all four versions fail (results in [findings](findings.md#rebuilding-cbss-correction), step 8).
3. **v4: dropped.** v3b fails, so the rebuild stops. Kept for reference: **effective session days.** The plan from before CBS's answer: Tuesdays + k, and Tuesdays + w × other working days, with k and w derived from the raw five-Tuesday effect ([findings](findings.md#rebuilding-cbss-correction), step 9). It needs the other working days (Monday, Thursday, Friday) and the movable holidays (Easter Monday +1, Ascension Day +39, Whit Monday +50 from Easter Sunday; Good Friday −2 behind a flag) in `dim_periods`, as weekday counts like the Tuesday and Wednesday counts.
4. **Stop there.** What the scored versions do not explain (sole proprietorships corrected close to proportionally, 2017, the spread within a year) is recorded as the limit of a calendar rule. Then on to gold and the model.

### Next up

- **a. Session-day correction: finish the rebuild** (method and v1 result in [findings](findings.md#rebuilding-cbss-correction)). v2 (holidays excluded) is built. v3 (CBS's stated rule) and the scoring are steps 1–2 of the "Now" list. Then: (1) compare counts as well as factors (predicted count = uncorrected × predicted factor), to separate rounding from method; (2) estimate any per-type parameter (the share in v3b, k in v4) per year as well, so 2017 sole proprietorships shows as a year of its own, with a robust summary (e.g. the median over years) per type. Every version stays a view of its own, with the same summary, so the steps can be compared side by side.
  - **Check for the model, more important than an exact rebuild:** is the five-Tuesday effect in the big sections (e.g. trade, construction) about the same as nationally? If so, one effect per type across sectors is justified, whatever CBS does.
  - **Note on the fallback in the decision rule** (CBS's national factor for every sector): if CBS estimates the effect per series, that factor carries its quirks (sole proprietorships close to proportional, 2017) into every sector. Weigh this before choosing the fallback; the model can take effective session days as input and estimate the effect itself. CBS itself notes that its method gives different results on sector figures, because sectors can have different shares of bankruptcies on Tuesdays/Wednesdays ([findings](findings.md#cbss-correction-method)).
  - Also open: compare v1's implied session days per type with the raw five-Tuesday effect, which is almost the same for both types (see [findings](findings.md#the-five-tuesday-effect)).
  - Recreate the comparison of the two CBS tables (`sql/analysis/83085_vs_x_comparison.sql`, never committed). Its monthly part continues in `analysis.session_day_factor_by_month`, which already uses both parts and shows the weekday counts; the annual check (every year equal) has no file now.
  - Also open, in the comparison of the two CBS tables: use both parts (`A028820` + `A047597`), the level 0 row from the sector level mapping instead of the code `T001081`, a join that shows periods that exist in only one table, and per month the difference, ratio and the weekday counts from `dim_periods` (see [findings](findings.md#the-two-cbs-tables-side-by-side)).
- **b. Type mapping: the rest.** Silver and gold read `is_total` (see [silver](silver.md#silverdim_typesofbankruptcies)). Still hardcoding `'A047596'`: `qa.silver_total_type` (see c). Done when no type code is left outside `control`.
- **c. QA:** generalise `qa.silver_total_type` to "total = sum of the non-total types, per source table", reading `control.type_totals`; add a check for types without a mapping (like `qa.silver_sectors_without_level`).

### Then

1. **Multi-table bronze, the rest.** Still to do: (b) filter the control tables on `table_loaded`; check that the `82244ENG` figures come out unchanged (row counts, sum of the measure); (c) drop the old bronze tables; (d) build the `83085ENG` silver views. For the comparison, the `83085ENG` type matching `sbi_0` is not its total (`T001243` also includes natural persons without a sole proprietorship, `A041718`) but `A028820` + `A047597`, the same two parts gold uses.
2. **`dim_periods`:** the other derived date attributes in the backlog (see [silver](silver.md#silverdim_periods)).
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
- [ ] Analysis: do five-Tuesday months have more bankruptcies? Check the Tuesday count against CBS's own correction (`83085NED` vs silver `sbi_0`). Is there seasonality after that correction (2009–2021 only)? (Rebuild v1, v2 and the raw effect are done, see [findings](findings.md#court-session-days).)
  - [x] Rebuild v3: CBS's stated rule (v3a as stated, v3b with separate Tuesday and Wednesday weights per type) and one scoring view for all versions against the decision rule
  - [ ] Compare counts as well as factors
  - [ ] Rebuild stopped (v3b fails, v4 dropped). Decided 2026-12-16: not the fallback (CBS's national factor for every sector), because CBS's answer of 2026-12-09 says sectors can differ; the model gets the court days per month as an input and estimates the effect itself. To settle before model v1: (1) the [model spec](model-spec.md) puts log(session days) in the offset, which fixes a fifth Tuesday at +25%, while the data shows about +18%, so the effect has to be estimated as a coefficient; (2) which count goes in, Tuesdays minus holidays (v2) or the weighted days (v3b)
  - [ ] Five-Tuesday effect per big section against the national effect
- [ ] Filter the control tables on `table_loaded`, drop the old bronze tables (no view reads them any more)
- [ ] Silver views for `83085ENG`
- [ ] Type mapping: a QA check for unmapped types, `qa.silver_total_type` generalised to total = sum of non-total types per source table, and the analysis views on `is_total` (silver and gold done)
- [ ] `dim_periods`: other derived date attributes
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
- [ ] Cleanup: the session-day rule in the rebuild views (`tuesdays - tuesday_holidays` in v2 and the 2017 check, three times in the first CTE) as one column, so a rule change is made in one place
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

- **`83085ENG`: corrected months of the current year change at year end.** CBS rescales every month of a year so the months add up to the annual total ([findings](findings.md#cbss-correction-method)). Check which status CBS gives these months until then. If a month is `Definitief` before the year-end correction, the incremental load skips the revision; the current year of this table would then have to be reloaded until the year is complete.
- **`83085ENG`: CBS revises its correction method in 2027.** Expect a break in the series and a reload of its facts. The session-day rebuild and the national long history compare against the current method.
- **Two definitions of a complete year.** `analysis.session_day_rebuild_proportional` and `analysis.session_day_rebuild_holidays` count 12 months per year in `analysis.session_day_factor_by_month` (so both CBS tables must have the month); the `analysis.session_day_tuesday_effect_*` and `analysis.session_day_wednesday_effect_*` views use the published `JJ` rows in `dim_periods`. Both give 2009–2025 today. Once `dim_periods` has a published-months count or a complete-year flag, both can read it.
- **`analysis.session_day_rebuild_2017_monthly_check` copies the v2 logic** for one question (2017 sole proprietorships). A change to v2 does not reach it. Fine for a record of a check; if v2 keeps counts and both factors in its output, the same check becomes a filter on v2.
- **`analysis.session_day_tuesday_effect_by_month` reads the month of the year from the key text** (`RIGHT(period_key, 2)`). It works for `YYYYMMnn` keys but depends on the key format. Once `dim_periods` has `month_of_year` (backlog under [`silver.dim_periods`](silver.md#silverdim_periods)), read it from there.
- **Same-month check on the old baseline.** The table in [findings](findings.md#the-five-tuesday-effect) is from the 11-month baseline. Re-run `analysis.session_day_tuesday_effect_by_month` and update it; drop the old `analysis.session_day_effect_*` views if they are still in the database.
- **The type total check has no file in `sql/qa`.** Its query is in `sql/analysis/total_type_noncorrected_check.sql`, which creates `analysis.silver_total_type_noncorrected_check`. Gold relies on this check, so it belongs in QA (see [QA vs analysis](qa.md#notes)).
- `silver.fact_bankruptcies.bankruptcies` is not cast. Its type is whatever pandas chose for the bronze column. Cast it to integer in silver so gold and QA do not each have to.
- **SIC unknown:** group 4 (*SIC unknown*) sits under the 1st-digit root, so it counts as part of the section level and is in `gold.bankruptcies_monthly_sbi_1` (21 sectors, confirmed 2026-11-13). It stays in, in gold and in the model (see [findings](findings.md#where-are-the-zeros)).
- **`qa.silver_total_type` hardcodes the three type codes.** It should read `is_total` or `control.type_totals`, as gold does now.
- An early run created a stray `qa` schema in the default `postgres` database. Drop it there (connected to `postgres`, not `bankruptcies`).
- In the notebook, the lookup-load cell uses `engine` before the *Connect to PostgreSQL* cell defines it. A clean run from top to bottom fails. (The notebook is exploration only; the ingest runs from `scripts/ingest.py`.)
