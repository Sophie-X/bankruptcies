# Analysis findings

Questions answered before modelling. The queries are kept as views in schema `analysis` (`sql/analysis/`), so the reasoning stays in the repo. Nothing downstream reads them, except where a view became a QA check.

- [Where are the zeros?](#where-are-the-zeros)
- [Which type is the total?](#which-type-is-the-total)
- [Court session days](#court-session-days): the five-Tuesday effect, and how CBS corrects for it

## Where are the zeros?

Views: `analysis.zero_profile_per_sector_type`, `analysis.zero_profile_per_sector_level` (2026-11-18). Monthly, 214 months per series:

| Level | Series (sector × type) | Share of zero months | Series with > 50% zeros |
|---|---|---|---|
| `sbi_0` (total) | 3 | 0% | 0 |
| `sbi_1` (sections) | 63 | 30% | 19 |
| `sbi_2` | 255 | 53% | 139 |
| `sbi_3` | 795 | 73% | 604 |

- **At section level the zeros are concentrated in a few sectors**, not spread evenly: *T Activities of households* is 0 in every month for every type; *B Mining*, *O Public administration* and *D Electricity* are 60–98% zeros even for the total; and sole proprietorships are sparse in many sectors.
- **Zeros are kept.** They are real observations, and dropping sparse sectors would skew the picture. Instead they shape the method: count models (Poisson / negative binomial) rather than a plain linear model, one model across all sectors (sparse series borrow from busy ones), and an absolute error metric per sector (percentage errors break on zeros). A constant series like T adds no signal; a perfect score on it says nothing about the model.
- **The warning definition has to work for small and large sectors.** One bankruptcy already doubles the normal level of a sparse sector.
- **Finer levels are thin.** At `sbi_3` three out of four months are zero, so testing finer levels is an experiment that may score worse for that reason alone.
- **SIC unknown stays in.** Its bankruptcies are real; only the sector is unknown, and leaving them out would undercount the total. In the model it has no sector-specific indicators. Its size also depends on registration practice, so a sudden rise in its share is an early sign of classification trouble (e.g. the SBI 2025 switch): a candidate QA check later.

## Which type is the total?

**`82244ENG` (uncorrected).** For every sector and period in silver, at every sector level and every period type, `A047596` minus (`A047597` + `A028820`) is 0: the query for differences (`IS DISTINCT FROM 0`) returns no rows (confirmed 2026-11-18). The view compares per `sector_key` and `period_key`, so levels and period types are never mixed, and a missing total or missing parts would also show up as a difference (NULL is distinct from 0). Gold depends on the answer staying true, so the check runs as a QA check (`qa.silver_total_type`; see [QA](qa.md) for where its file is). So `A047596` is exactly the sum of the other two. Gold therefore keeps only the two parts, and the model's target (bankruptcies per sector and month) is their sum. The zero patterns pointed the same way before the check: a total can only be 0 when all its parts are 0, so it always has the fewest zero months (e.g. Mining: sole proprietorships 0 in all months, total = companies).

**`83085ENG` (corrected for session days).** Does `T001243` (*Total legal forms all nationalities*) equal the sum of the other three types (`A041718`, `A028820`, `A047597`) in every period of `bronze.raw_83085eng_facts`? Same logic as the `82244ENG` check, run once as a query (`analysis.total_type_corrected_check`). The mapping in `control.type_totals` marks `T001243` as the total on the strength of its title and description only; "all nationalities" could point to a part that is not in the table.

- **Result (2026-11-26): mapping confirmed, with ±1 rounding.** 14 of 778 periods differ, every one by exactly 1 (7 × +1, 7 × −1; `difference` = total − sum of parts). All are in 2009–2012: ten months, and the quarters 2009 Q1 (−1) and Q3 (+1), which follow from their months. Within each year the monthly differences add up to 0, and no year differs. Explanation: every series in this table is corrected for session days and then rounded to whole numbers, total and parts separately (table description: *uitkomsten gecorrigeerd voor de effecten van zittingsdagen*), so the rounded parts do not always add up to the rounded total. The table has no uncorrected column to confirm this directly. Why only 2009–2012 is not known.
- **Consequence:** take each figure as published; do not derive the `83085ENG` total from its parts or the reverse. The ±1 is noise next to monthly counts in the hundreds.
- **For QA:** the average difference (0) hides the offsetting errors; report the number of periods that differ, the sum of absolute differences and the largest one, and accept |difference| ≤ 1 for this table. The check still uses the code `T001243`; once generalised it reads `control.type_totals` instead.

## Court session days

Courts usually pronounce bankruptcies on one fixed weekday, mostly Tuesday, so a month has four or five session days. CBS publishes a national series corrected for this (`83085ENG`), but no corrected figures per sector. The model needs the effect per sector, so this project measures it and rebuilds CBS's correction (see the [model spec](model-spec.md#design-choices)).

### The five-Tuesday effect

**Question:** across 2009–2025, how many more bankruptcies does a five-Tuesday month have than a four-Tuesday month, per type? Month level, uncorrected counts only (`82244ENG`): the annual totals of the two CBS tables match, so a year-level comparison would show nothing. The **months** with a Tuesday holiday (`holidays > 0`) are left out, not whole years: in a plain comparison there is no annual rescaling, so a holiday only affects its own month. Each month is compared with its own year (as a ratio to the year's monthly average), because the level moves a lot between 2009 and 2025 and the mix of four- and five-Tuesday months differs per year. For scale: fully proportional would be 5 ÷ 4 = +25%; rebuild v1 (below) suggests companies sit below that.

**Result (2026-12-03, `analysis.session_day_effect_summary`):** 194 months per type (126 with four Tuesdays, 68 with five), 2009–2025 minus the 10 holiday months; complete years derived from the published `JJ` rows in `dim_periods`. Ratio to the year's average month (average of monthly ratios, every month weighted equally):

| Type | 4 Tuesdays | 5 Tuesdays | Five vs four |
|---|---|---|---|
| Companies and institutions | 0.941 | 1.110 | **+17.9%** |
| Sole proprietorships | 0.943 | 1.105 | **+17.1%** |

Check: per type, the two groups weighted by their months give exactly 1.000, as they must. A fifth Tuesday adds 25% session days and about 18% bankruptcies, so an extra session day is worth about 0.7 of an average one, for both types.

- **Open: this does not match rebuild v1.** v1 found CBS corrects companies *less* than proportional and sole proprietorships close to proportional; the raw effect here is almost the same for both types. If both hold, CBS's correction over-corrects sole proprietorships relative to their own data. Not needed for the post (which uses the raw effect); check before rebuild v2 and v3 (β per type), e.g. by comparing v1's implied session days per type with this result.
- **Robustness per year (2026-12-03, `analysis.session_day_effect_by_year`: 32 of 34 year × type rows higher with five Tuesdays, 2 higher with four, no ties):** five-Tuesday months average higher than four-Tuesday months in **17 of 17 years for companies** and **15 of 17 for sole proprietorships** (not in 2018 and 2021, years with only about 40 and 23 sole-proprietorship bankruptcies a month, where a few cases move a month by 10–20%).
- **Same-month check (2026-12-03, `analysis.session_day_effect_by_month`):** does the effect hold when month length and season are the same? The all-months comparison could partly reflect them: every February in 2009–2025 had four Tuesdays, and a five-Tuesday month always has 29–31 days. So each calendar month is compared only with itself: per type and month of the year, the average `ratio_to_average` of the five-Tuesday months against that of the four-Tuesday months (five ÷ four − 1, the same calculation as above). February drops out, because it had no five-Tuesday month in this period. 109 four- and 68 five-Tuesday months per type; with the 17 Februaries that is the 194 above.

  | Month | Companies: 4 / 5 Tuesdays (months) | Companies: gap | Sole prop.: gap |
  |---|---|---|---|
  | Jan | 10 / 5 | +18.2% | +8.3% |
  | Mar | 9 / 8 | +32.3% | +18.2% |
  | Apr | 11 / 4 | +26.1% | +32.8% |
  | May | 8 / 7 | +15.3% | +15.4% |
  | Jun | 12 / 5 | +22.1% | +23.8% |
  | Jul | 10 / 7 | +27.4% | +26.9% |
  | Aug | 10 / 7 | +13.3% | +19.8% |
  | Sep | 12 / 5 | +9.4% | +7.5% |
  | Oct | 10 / 7 | +22.2% | +23.8% |
  | Nov | 12 / 5 | +39.9% | +20.7% |
  | Dec | 5 / 8 | **−8.1%** | +18.2% |
  | **Average of the 11 gaps** | | **+19.8%** (median +22.1%) | **+19.6%** (median +19.8%) |
  | **Months higher with five Tuesdays** | | **10 of 11** | **11 of 11** |

  The month counts are the same for both types. *Conclusion:* month length and season do not explain the effect; compared within the same calendar month it is about 20%, slightly above the all-months +17.9% / +17.1%. *The one exception,* December for companies, rests on only 5 four-Tuesday Decembers (four were left out as holiday months) in Christmas week. The averages and counts over the 11 months are taken over the rows of the view, every month weighted equally.
- **Chart:** every month's ratio as a dot, four vs five Tuesdays, one panel per type, averages as bars; made from the month-level export for the LinkedIn post on the Tuesday effect (10 December 2026; the chart is kept with the post in Notion, not in the repo). Optional: the weighted version (ratio of sums) as a check that the year weighting does not matter.
- **Views,** files in `sql/analysis/`, built in this order:
  - `analysis.session_day_effect_monthly`: one row per month and type (national row through the sector level mapping, the two parts without the total, months only, Tuesday-holiday months left out, complete years from the published `JJ` rows): count, the year's average month (`AVG() OVER` per year and type, so it averages only the months left in), and `ratio_to_average`.
  - `analysis.session_day_effect_summary`: per type and number of Tuesdays, the average ratio and the number of months.
  - `analysis.session_day_effect_by_year`: per year and type, the average month with four and with five Tuesdays and which is higher. Raw counts are fine here: within one year every month has the same divisor, so the comparison matches the ratios.
  - `analysis.session_day_effect_by_month`: per month of the year (read from `period_key`) and type, on `analysis.session_day_effect_monthly`: the average `ratio_to_average` and number of months with four and with five Tuesdays, and the gap (five ÷ four − 1). Only months that have both groups (`HAVING`), so February drops out.

### The two CBS tables side by side

**First result (2026-11-26, `sql/analysis/83085_vs_x_comparison.sql`; the file is not in the repo and will be recreated, see the [roadmap](roadmap.md#next-up)):** companies and institutions (`A047597`) only, national row of `82244ENG` against `83085ENG`, 302 shared periods. Differences per month are expected, because one table is corrected and the other is not; the comparison has to separate expected from unexpected differences.

- **Every year matches exactly** (sum over all `JJ` periods 76,879 on both sides), so both tables describe the same population and the session-day correction only shifts bankruptcies between months within a year.
- Quarters and months differ. In each table the quarters are the sum of their months. The monthly gaps follow the calendar: in the months checked by hand (2009 and 2010), every month with five Tuesdays has a higher uncorrected count (e.g. 2009MM03: 678 uncorrected vs 605 corrected) and every four-Tuesday month a lower one (2009MM01: 464 vs 490); the gap is around 10% of the month.
- Totals across period types are not comparable with each other: `KW` and `MM` include the provisional 2026 periods, `JJ` only complete years.
- **Open:** (1) the filter tests `A047597` twice, so sole proprietorships (`A028820`) are not in it yet; the comparison should use both parts; (2) the sector filter uses the code `T001081` instead of the level 0 row from the sector level mapping; (3) the inner join hides periods that exist in only one table; (4) per month: difference, ratio and `dim_periods.session_days`, to test the Tuesday rule against CBS's ratio.

### CBS's correction method

**Not published (checked 2026-11-29).** The table description and the research description (*onderzoeksbeschrijving Faillissementen*) say why CBS corrects (courts mostly sit on Tuesday, so a month has 4 or 5 session days) but not how: no formula, no average, nothing on public holidays. The one property known from the data is that the correction keeps each annual total intact (see above). CBS's news releases confirm that sector figures are not corrected.

**Question sent to CBS Infoservice on 2026-11-29** (contact form, theme *Enterprises*): (1) Tuesdays or actual session days per court; (2) are public holidays on a session day subtracted; (3) a fixed average (about 4.35 a month) or per year, and is the annual total kept on purpose; (4) can the national monthly factor be applied to sector figures. The answer is recorded here when it arrives.

### Rebuilding CBS's correction

The correction is reverse-engineered from CBS's own figures (in `analysis`, months only, both parts `A028820` + `A047597`, national row via the sector level mapping, 2026 flagged as provisional):

1. **CBS factor per month** = corrected ÷ uncorrected, next to `dim_periods.session_days`. A factor rather than a % difference, so it compares directly with the Tuesday rule. An average month has 52.18 ÷ 12 ≈ 4.35 Tuesdays, so a plain Tuesday rule predicts about 4.35 ÷ 4 ≈ 1.09 for 4-Tuesday months and 4.35 ÷ 5 ≈ 0.87 for 5-Tuesday months. Rounding is no issue (±1 on about 500 a month ≈ 0.2%). Views: `analysis.session_day_factor_by_month`, `analysis.session_day_factor_by_year`.
2. **Per session-day group (4 / 5):** average, minimum and maximum factor. Averages near 1.09 / 0.87 with a small spread = CBS is essentially counting Tuesdays.
3. **Outliers against public holidays on a Tuesday:** 2012 Dec (Christmas), 2013 Jan (New Year's Day), 2013 Apr (Queen's Day), 2015 May and 2020 May (Liberation Day, only a day off every five years; unclear whether courts close), 2017 Dec (Boxing Day), 2018 Dec (Christmas), 2019 Jan (New Year's Day), 2021 Apr (King's Day), 2023 Dec (Boxing Day). If these months behave like one session day fewer, CBS subtracts holidays and `control` gets a holiday list.
4. **Annual rescaling:** a plain ratio does not keep the annual total, CBS's correction does. Check whether the factors within a year are nudged so they balance (e.g. lower 4-Tuesday factors in years with many 5-Tuesday months).
5. **Decision rule (set 2026-11-29, before the results).** Compare our factor (Tuesday rule) with CBS's factor per month in a **Bland–Altman** comparison, the standard way to test whether a new measurement method agrees with an established one: the bias (mean difference, is ours systematically too high or too low?) and the limits of agreement (bias ± 1.96 × the standard deviation of the differences, covering about 95% of months). **Accept** the Tuesday count (plus holidays and annual rescaling if those checks call for them) for the sectors when (a) the typical month, the median absolute difference, is within **2%**, and (b) at least **95%** of months are within **5%**, with every month outside 5% explained (e.g. a public holiday on a Tuesday). **Otherwise** use CBS's monthly factor (corrected ÷ uncorrected) for every sector; that assumes the calendar effect is the same in every sector, which is reasonable because all bankruptcies go through the same court sessions.
   - *Why these margins.* There is no universal accepted error; the margin is set from the use, before testing (an equivalence margin). 2% is a small part of the ±10% effect being corrected (factors about 0.87 and 1.09), so the correction captures most of it. 5% is a fifth of the model's 25% event threshold, so a correction error that size cannot make a sector look like an event on its own. Two parts, because a median can look fine while a few months are badly wrong, and those months are where false alarms would come from. Forecast rules of thumb (e.g. MAPE under 10% = highly accurate) are not used: a 10% error would be as large as the effect itself.
   - *Expected.* Holiday months will probably miss by more than 5% with a plain Tuesday count (one of five session days lost is a 20% change); if the misses are exactly those months, add the holiday list. Misses in other months mean the Tuesday count does not explain CBS's method well enough, so the fallback applies.
   - *Why the annual totals match (hypothesis).* In official statistics, adjusted series only sum to the unadjusted annual totals when they are benchmarked to them; several statistics offices describe benchmarking on annual totals with a multiplicative Denton method (ESS guidelines on seasonal adjustment). Not confirmed for `83085`; part of the question to CBS.
6. **Result v1 (2026-12-02): proportional rule.** `analysis.session_day_rebuild_proportional` (file `session_day_correction_rebuild_proportional.sql`), summary per year and session-day group in `analysis.session_day_rebuild_proportional_summary`. Steps 1, 2 and 4 in one rebuild. Kept as the baseline that later versions are compared with, and as the first step of the write-up.
   - *Method.* Per month and type: **pace** = uncorrected count ÷ `session_days` (bankruptcies per session day). Per year and type: **standard session days** = Σ uncorrected ÷ Σ pace (window sums with `PARTITION BY year`: sum first, then divide; dividing per row only gives the month's own session days back). This is the number of session days every month gets in the corrected series: a pace-weighted average of the year's session days (2009 companies: 6,942 ÷ 1,608.25 = 4.317, against a plain 52 ÷ 12 = 4.333), and the one number for which the predicted months add up to the uncorrected annual total, as CBS's do. **Predicted factor** = standard session days ÷ the month's `session_days`, compared with **CBS's factor** = corrected ÷ uncorrected. Only uncorrected counts and the calendar go into the prediction; CBS's corrected figures are used only in the comparison. Complete years only (2009–2025).
   - *Assumption.* A month's count = that month's pace × its session days: an extra Tuesday adds one more day at that month's pace (courts rule on the petitions of roughly a week per sitting). The pace itself may differ from month to month; only the calendar part is removed. Session days = calendar Tuesdays, because CBS says courts *mostly* sit on Tuesday; bankruptcies pronounced on other days would weaken the effect.
   - *Direction: consistent, and damped.* Companies: CBS − predicted is negative in nearly every 4-Tuesday month and positive in every 5-Tuesday month (yearly averages about −0.01 to −0.03 and +0.02 to +0.04 in the years without a holiday), so CBS corrects companies **less** than full proportionality. 2009: January (4) CBS 1.056 vs 1.079 predicted, March (5) 0.892 vs 0.863. In session days CBS acts as if January had about 4.09 and March about 4.84 (standard ÷ CBS factor): a gap of about 0.75 day instead of 1. Sole proprietorships: the same direction, but much smaller and less consistent (several months with the opposite sign), so close to proportional. **The effect differs by type**, so the model needs a session-day effect per type.
   - *Outliers: holidays.* The large positive maxima in the 4-Tuesday group (+0.12 to +0.34, against about 0 in other years) fall exactly in the years with a fixed holiday on a Tuesday in a 4-Tuesday month: 2012, 2015, 2017, 2018, 2020, 2021, 2023. That month had 3 sittings; CBS corrects for it, the plain Tuesday count does not. 2013 (New Year's Day and Queen's Day on a Tuesday, both in 5-Tuesday months) is off in both groups. A holiday also distorts the standard session days of the whole year, so the other months of that year are off too. Answer to step 3: CBS subtracts holidays (Liberation Day included, in 2015 and 2020). This is why `dim_periods` has `holidays` and `session_days_excl_holidays` (see [silver](silver.md#silverdim_periods)).
   - *Left over.* Months in the same year and group still differ (2009 companies, 4-Tuesday months: −0.003 to −0.035). Rounding explains about ±0.001 for companies (about 500 a month) and about ±0.01 for sole proprietorships (about 90 a month), so for companies this is method: CBS does not apply one fixed calendar rule per year. Probably not reproducible from outside; to be recorded as the limit of a calendar rule.
   - *Not yet scored against the decision rule (step 5).*
   - *For the model this is not a blocker.* The model takes session days (excluding holidays) as input and estimates the effect per type itself. The rebuild explains and sizes the effect; it does not have to reproduce CBS exactly.
7. **Next versions:** v2 on `session_days_excl_holidays`, v3 with damping per type, counts next to factors, each scored against step 5. Every version stays a view of its own, with the same summary, so the steps can be compared side by side. See the [roadmap](roadmap.md).
