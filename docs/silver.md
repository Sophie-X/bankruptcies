# Silver layer

Silver is a small star schema: one fact view and three dimension views. Every view only cleans, types and conforms. All sector levels and all period types (months, quarters, years) are kept, so gold can use any of them. The one filter is a data-quality rule in the fact: rows with an impossible count are dropped (see below).

Silver reads the `82244ENG` bronze tables (`bronze.raw_82244eng_*`). Silver views for `83085ENG` are on the [roadmap](roadmap.md).

> ⚠️ **Double counting.** The fact contains every sector level **and** every period type. Each bankruptcy therefore appears once per level and once per period type (month, quarter, year). Never `SUM` over it without filtering to exactly **one** sector level and **one** period type.

## `silver.fact_bankruptcies`

Keys + measure only. Source: `bronze.raw_82244eng_facts`.

| Column | Source / logic |
|---|---|
| `period_key` | trimmed, e.g. `2024MM03` → `dim_periods.period_key` |
| `sector_key` | trimmed → `dim_sectors.sector_key` |
| `type_key` | trimmed → `dim_typesofbankruptcies.type_key` |
| `bankruptcies` | `pronouncedbankruptcies_1` |

**Rule: only rows with `bankruptcies >= 0` are kept.**

- Negative counts are impossible, so they are dropped here and gold does not need its own filter.
- `>= 0` also drops **nulls** (a comparison with null is never true). Today this changes nothing: CBS leaves no cell empty, so bronze has no nulls (see [data source](data-source.md)). If nulls ever reach bronze, decide whether to keep dropping them or to let them through as "unknown". Dropping a row removes the month from a time series; a null keeps the row and shows it as unknown.
- **Zeros are kept on purpose.** A zero is a real observation ("no bankruptcies in this sector this month"). Dropping zeros would inflate averages per month, leave gaps in time series, break year-on-year comparisons and make "months without a bankruptcy" impossible to count. Many zeros are normal at a detailed grain: the data is sparse, not wrong.
- The rule is watched by QA: the bronze vs silver row count shows how many rows it dropped (see [QA](qa.md)).

Period type, dates, session days and status live in `dim_periods`, so they are derived in one place only.

**Naming:** each key has the same name in the fact and in its dimension (`period_key`, `sector_key`, `type_key`), so joins can use `USING (...)`. The values are CBS's own codes, not surrogate keys; `_key` follows CBS's `Key` column and the ingest (`add_keys`). Dimension attributes take the same prefix (`sector_title`, `type_title`, …).

## `silver.dim_periods`

One row per period, **generated from the calendar**: every month, quarter and year from the first CBS period up to 31 December of the year after the last CBS month. CBS's title and status are attached afterwards with a LEFT JOIN, so periods CBS has not published (yet) keep their row. One period dimension, not a second calendar next to it. Built in steps (CTEs):

1. `p`, `pt`, `ped`: the CBS periods (`bronze.raw_82244eng_periods`) with status from `control.load_periods` (trimmed key, `table_loaded = '82244ENG'`) and start/end dates. Used for the CBS attributes and for the bounds of the calendar.
2. `g`: one row per day (`generate_series`), LEFT JOIN `control.public_holidays`, with a count of Tuesdays, Wednesdays, Tuesday holidays and Wednesday holidays per day. The holiday rules live here, once.
3. `s`, `kw`, `jj`: months, quarters and years, each grouped from the days in `g` (`DATE_TRUNC` / `EXTRACT`), with the four counts summed. Because all three count the same days, a quarter always equals the sum of its months.
4. `sped`: the three stacked with `UNION ALL` (the spine).
5. Final select: spine LEFT JOIN `ped` on the key.

The join to `control.load_periods` filters on `table_loaded = '82244ENG'` as well as the key: other source tables share the same period keys, so a join on the key alone would return each period once per table.

| Column | Source / logic |
|---|---|
| `period_key` | built from the calendar in CBS's format, `YYYYMMnn`, `YYYYKWnn`, `YYYYJJ00` (month and quarter padded to two digits with `LPAD`), so the joins to the facts keep working |
| `period_type` | `MM`, `KW` or `JJ`, set per branch |
| `period_start_date` | first day of the period (`DATE_TRUNC` on month / quarter / year) |
| `period_end_date` | start + 1 month / 3 months / 1 year − 1 day, cast to `date` |
| `period_status` | status from `control.load_periods`; NULL for periods CBS has not published |
| `is_provisional` | `period_status <> 'Definitief'`; true when there is no status, so every future period is provisional |
| `period_title` | the current CBS title, used by the drift check; NULL for periods CBS has not published |
| `tuesdays` | number of Tuesdays in the period, every period type, holidays included |
| `wednesdays` | number of Wednesdays in the period, holidays included |
| `tuesday_holidays` | Tuesdays in the period that are a public holiday under `control.public_holidays`: the date matches a rule, the year is within the rule's first and last year, and a lustrum-only rule only counts in years divisible by 5 |
| `wednesday_holidays` | the same for Wednesdays |
| `is_published` | true when CBS lists the period (a row in `bronze.raw_82244eng_periods`, so `ped.period_key` is not NULL after the LEFT JOIN). Use it wherever "published" is meant: the view also holds future periods that CBS has not published |
| `period_year` | year of `period_start_date`, as an integer |

**Weekday counts, not session days.** Silver holds calendar facts only: one count per weekday, and the holidays on it. Which days count as court session days is a rule (CBS uses Tuesdays and Wednesdays, see [findings](findings.md#cbss-correction-method); the five-Tuesday effect uses Tuesdays), so it is derived downstream, in `analysis` now and in gold once the rebuild has picked one. With every Tuesday counted, `analysis.session_day_rebuild_proportional` stays reproducible.

**Horizon.** The calendar runs from the earliest CBS start date to the last CBS end date, truncated to the year, + 2 years − 1 day: always 31 December of the following year (now 2027-12-31). Derived, not a fixed date, and always complete years, so the last quarter and year are never cut off. Today that covers the model's three-month window with room to spare.

**Holidays as rules, not dates:** `control.public_holidays` (`sql/control/public_holidays.sql`), one row per rule: day, month, name, first year, last year, lustrum only. The rules are data; the dates are derived for every year, so the future is covered without upkeep. Primary key (`day`, `month`, `start_year`), so a holiday that changes its date or rule gets a new row and the old one is closed by its last year. "Still applies" is stored as last year 9999 (not NULL), so every query can use a plain `BETWEEN`. Loaded with an upsert, so rerunning the script keeps 6 rows.

| Holiday | Date | Applies |
|---|---|---|
| New Year's Day | 1 Jan | always |
| Queen's Day | 30 Apr | until 2013 |
| King's Day | 27 Apr | from 2014 |
| Liberation Day | 5 May | lustrum years only (year divisible by 5) |
| Christmas | 25 Dec | always |
| Boxing Day | 26 Dec | always |

*Why six rules are enough:* Easter Monday, Ascension Day and Whit Monday always fall on a Monday or Thursday, never on a Tuesday; King's Day on a Sunday moves to Saturday.

**Grouping on output names.** `s`, `kw` and `jj` group by their own output aliases (`period_key`, `period_type`, …). PostgreSQL allows this, but in `GROUP BY` an input column with the same name wins over the alias. That is why the periods are grouped from the days in `g` (which only has `session_date` and the counts) and not from the month rows: grouping quarters from `s` would silently group by the month's own key and dates.

**Checked 2026-12-02:** all 323 rows exported and compared in Python with an independent calendar calculation using the same six rules: `session_days`, `holidays` and `session_days_excl_holidays` equal in every row. No duplicate keys, no NULL in `is_published`.
- 302 published periods: 214 months (2009-01 to 2026-10), 71 quarters (to 2026 Q3), 17 years (2009–2025). 21 not published: 2026 Nov–Dec, 2026 Q4, the year 2026 (CBS lists a year once it is complete) and every period of 2027.
- Tuesday holidays in exactly the ten months of 2009–2025 (2012 Dec, 2013 Jan, 2013 Apr, 2015 May, 2017 Dec, 2018 Dec, 2019 Jan, 2020 May, 2021 Apr, 2023 Dec), plus 2027 Apr (King's Day: 4 Tuesdays, 3 session days). 2015 and 2020 count Liberation Day (lustrum); 2026 May does not, although 5 May 2026 is a Tuesday. Years: 2013 has 53 Tuesdays and 51 session days.
- Months have 4 or 5 Tuesdays, most quarters 13 (2014 Q1 = 12, 2014 Q3 = 14), years 52, or 53 in 2013, 2019 and 2024, as before. Next future holiday months: 2028 Dec (Boxing Day), 2029 Dec (Christmas), 2030 Jan (New Year's Day).
- *To confirm:* title and status of the published periods identical to the previous version of the view.

**Checked 2026-12-11 (weekday counts):** all 323 rows exported and compared in Python with an independent calendar calculation using the same six rules: `tuesdays`, `wednesdays`, `tuesday_holidays` and `wednesday_holidays` equal in every row, every quarter equals the sum of its months, no duplicate keys.
- Wednesday holidays on 11 dates in 2009–2027: 2010-05-05 (Liberation Day, lustrum), 2012-12-26, 2013-12-25, 2014-01-01, 2016-04-27, 2018-12-26, 2019-12-25, 2020-01-01, 2022-04-27, 2024-12-25, 2025-01-01. None in 2026 or 2027.
- Tuesdays + Wednesdays minus their holidays: 6 to 10 per month. The minimum is 6, not 8, in Decembers where Christmas and Boxing Day both fall on a Tuesday or Wednesday (2012 and 2018: 8 − 2).

**Downstream of the generated calendar.** The view also holds unpublished periods up to the horizon, so every view that reads it has to say whether it means published periods.
- `qa.silver_freshness_check` takes "the latest month CBS lists" from `dim_periods` filtered on `is_published`.
- Views that start from the facts (gold, `qa.silver_complete_grid`, `qa.silver_orphaned_keys`, the drift check) drop unpublished periods through their joins; gold returns 8,988 rows. `qa.silver_duplicate_dimensions` is unaffected. The ingest does not read `dim_periods`.
- A CBS period the calendar does not generate (a key in another format, a period type that isn't generated) has no row in `dim_periods`; `qa.silver_orphaned_keys` catches its fact rows, so no separate check is needed.

**Changing a view's columns.** `CREATE OR REPLACE VIEW` can only **add** columns **at the end**. Existing columns must keep their name, type and position; inserting a column in the middle is read as renaming the column that was there, and PostgreSQL refuses (*cannot change name of view column*). Renaming, retyping or removing a column needs `DROP VIEW … CASCADE`, which also drops every view built on it (gold, QA), so those files have to be run again in dependency order. See the rebuild script in the [roadmap](roadmap.md#roadmap). A rename such as `period_date` → `period_start_date` is such a change: every view that reads the old name (gold, QA, analysis) has to be updated and rerun.

Backlog: derived date attributes from `period_start_date` (quarter number, month number, a sortable label such as `2025-03`, latest-period flag), so gold and the model don't each derive them. Next needed: `month_of_year`, which the `analysis.session_day_effect_*` views derive themselves from the key text. `analysis.session_day_effect_monthly` reads `period_year`; the rebuild views (`analysis.session_day_rebuild_*`, the 2017 check) still take the year from the key text and can read it too. Coverage: the calendar starts at the first `82244ENG` period (2009), so `83085ENG` periods before 2009 have no row; starting it from the earliest period across both tables would close that. Status: `is_provisional` comes from `82244ENG` only, while `83085ENG` keeps the whole current year provisional; per-table status may belong with each table's facts. Also check whether gold needs both `period_status` and `is_provisional`, since one is derived from the other.

## `silver.dim_sectors`

One row per sector, with its level. Source: `bronze.raw_82244eng_sectorbranchessic2008`.

| Column | Source / logic |
|---|---|
| `sector_key` | `key`, trimmed |
| `sector_title` | `title` |
| `sector_categorygroupid` | `categorygroupid` |
| `level_group` | root group id from the mapping |
| `level_description` | root title from the mapping |
| `level_name` | `sbi_0` … `sbi_3` from the mapping |

Joins: sector → **LEFT JOIN** `bronze.raw_82244eng_categorygroups` on its group → **LEFT JOIN** `control.sector_levels` on the root group, `COALESCE(parentid, id)`: the parent of the group, or the group itself when it has no parent. Every group that holds sectors has a parent (the total sector's group 1 sits under root 0), so in practice the join uses `parentid`; the fallback only guards against a sector placed directly in a root group. Both joins are left joins, so no sector can drop out; a sector without a level shows up with an empty `level_name` (see `qa.silver_sectors_without_level`).

## `silver.dim_typesofbankruptcies`

One row per type. Source: `bronze.raw_82244eng_typeofbankruptcy`. Columns: `type_key` (trimmed `key`), `type_title`, `type_description`, `is_total`.

`is_total` comes from `control.type_totals` (see [below](#type-mapping-controltype_totals)): **LEFT JOIN** on the trimmed key **and** `table_loaded = '82244ENG'`, both in the `ON`.
- **The table filter is needed.** The parts `A028820` and `A047597` are mapped for both source tables; a join on the key alone returns them twice, and gold doubles to 17,976 rows. Same reason as the `load_periods` join in `dim_periods`.
- **In the `ON`, not a `WHERE`.** A type without a mapping keeps its row, with `is_total` NULL: unknown, not "a part". Gold keeps such a type (`is_total IS NOT TRUE`), so it stays visible; a QA check for unmapped types is planned (see the [roadmap](roadmap.md)).

## Why fact + dimensions

The sector level is stored once, in the sector dimension. Comparing levels becomes a different filter in gold, without touching the fact. QA checks also get clear targets (fact, dimension, and the link between them). Gold joins fact and dimensions and filters to one level and one period type for each use.

*Trade-off:* the inner joins in the earlier single view (`bankruptcies_monthly`) also acted as a silent validation (unknown keys dropped out). Now that has to be an explicit QA check: fact keys that are missing from the dimensions.

## Sector levels

- **Starting level: SIC sections (1st digit, A–T, 20 sectors).** At this level each group has enough bankruptcies per month to build a model on.
- **Later:** test finer levels (2nd digit: 85 branches, 3rd digit: 265). These get sparse (many sector-months with 0 or very few bankruptcies), so they will probably need hierarchical or pooled models, where each branch borrows strength from its parent section.
- **Parent column (needed only for pooled models):** the nested category groups are empty, so the parent cannot come from `CategoryGroups`. Candidate sources: the SIC code at the start of the sector title (`011` → `01`), plus a small reference table for 2-digit branch → section (the official SBI 2008 ranges, e.g. 10–33 → C). Watch out: not every title starts with its code (*Other health care (no accommodation)* is 3-digit branch 869 but has no number).
- **Use CBS's published figures for every level; do not aggregate them yourself.** CBS suppresses or rounds some detailed cells for confidentiality, so sums of 3-digit figures would not match the official higher-level figures.

## Level mapping: `control.sector_levels`

A small table in `control` maps each root category group to a readable level name. Values: root 0 → `sbi_0` (total), root 2 → `sbi_1`, root 5 → `sbi_2`, root 7 → `sbi_3`. Roots 9 and 30 hold no sectors and are not mapped.

- **Maintained by hand, on purpose.** Which root counts as which level is an analysis decision, not something to calculate. Deriving the level from the group title (e.g. parsing "1st digit") would bring back the title dependency this design avoids.
- **Kept in version control.** `CREATE TABLE IF NOT EXISTS` + `INSERT ... ON CONFLICT (root_group_id) DO UPDATE` live in `sql/control/sector_levels.sql`. The upsert makes the file safe to run twice: a changed title or level name in the file overwrites the row, so the file stays the single source of truth. Comparable to a dbt *seed*.
- **An upsert never deletes.** A row removed from the file (or whose id changed) stays in the table until it is deleted by hand.
- **The table holds only the mapping; it joins nothing.** The silver sector dimension does the joining: sector → its category group → root group (`parentid` if set, otherwise the group itself) → **LEFT JOIN** the mapping on the root id.
- **Columns:** root group id (the key), level name, and the **expected root title** (e.g. *Branches 1st digit (SIC 2008)*). The title is not used for joining; it exists only for the sanity check below.

### Limitation: a hand-made mapping can go out of date

The mapping is keyed on CBS's group IDs. If CBS changes the category groups, the mapping can stop matching. The design aims to make every failure **visible** rather than silent:

| CBS changes… | Effect on the mapping | Caught by |
|---|---|---|
| the wording of a title | none: the join uses IDs | the title check raises a false alarm; update the stored title |
| which group a sector belongs to | none: the join follows the group | (nothing needed) |
| adds a new root or level | its sectors get a null level | *sectors without a level* check |
| renumbers, and an old ID disappears | its sectors get a null level | *sectors without a level* check |
| renumbers, and an old ID now means something else | sectors get the **wrong** level | *root title drift* check: stored title ≠ current title |

Without the title check, the last row would be a silent error. With it, every case either has no effect or makes a QA check fail.

How likely this is: low. SIC 2008 is a fixed classification and CBS rarely renumbers within a table. The bigger risk is CBS publishing a **new table** with a newer SBI classification; that would change codes, sectors and groups at once, and the sector dimension would need rework with any approach.

## Type mapping: `control.type_totals`

Which bankruptcy type is the total, per source table, in `sql/control/type_totals.sql` (`CREATE TABLE IF NOT EXISTS` + `INSERT ... ON CONFLICT (type_key, table_loaded) DO UPDATE`, like `sector_levels`).

| Column | Meaning |
|---|---|
| `type_key` | CBS type code |
| `table_loaded` | source table, same values as in the other control tables (`82244ENG`, `83085ENG`) |
| `is_total` | `boolean NOT NULL`: true for the total, false for a part |

Primary key: (`type_key`, `table_loaded`). The parts share codes across tables (`A028820` and `A047597` are in both), while each table has its own total (`A047596` in `82244ENG`, `T001243` in `83085ENG`), so the code alone is not unique.

- **Why a hand-made mapping.** CBS metadata has no field that marks the total: `CategoryGroupID` is empty for every type in both tables. Only the title says "Total", and the project does not match on titles. So the codes are written down once, here, and the views read the meaning instead of the code.
- **Every type gets a row, true or false.** A type without a row is therefore unknown, not "a part". A new CBS type shows up as unmapped instead of being counted silently (see the planned QA check in the [roadmap](roadmap.md)).
- **Rows written by hand, not generated** with `INSERT ... SELECT` from the bronze type tables. A generated insert would add every new CBS type automatically as `false`, which removes exactly that signal.
- **Status:** both totals are confirmed with data: `A047596` for `82244ENG` (2026-11-18) and `T001243` for `83085ENG` (2026-11-26, within rounding). See [findings](findings.md#which-type-is-the-total). `silver.dim_typesofbankruptcies` reads it for `82244ENG`; nothing reads the `83085ENG` rows yet.
