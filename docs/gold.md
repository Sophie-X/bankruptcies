# Gold layer

Gold holds business logic only: the grain, scope choices (period type, sector level) and derived measures. Data-quality rules stay in silver; gold trusts silver.

## `gold.bankruptcies_monthly_sbi_1`

Monthly bankruptcies per SIC section: the target for the [early warning model](model-spec.md). Source: `sql/gold/bankruptcies_monthly_sbi_1.sql`.

| | |
|---|---|
| Grain | one row per month × sector (level `sbi_1`) × type of bankruptcy (the two parts only, not the total) |
| Joins | `silver.fact_bankruptcies` → `dim_periods`, `dim_typesofbankruptcies`, `dim_sectors`, all `INNER JOIN` |
| Filters | `period_type = 'MM'`, `level_name = 'sbi_1'` and type not `A047596` (the total): scope choices only, no data-quality filters |
| Columns | `type_key`, `type_title`, `type_description`, `sector_key`, `sector_title`, `level_name`, `period_key`, `period_type`, `period_start_date`, `period_end_date`, `period_year`, `period_status`, `is_provisional`, `session_days`, `session_days_excl_holidays`, `bankruptcies` |
| Size | 8,988 rows = 214 months × 21 sections × 2 types (checked on a fresh database, 2026-11-22; again 2026-12-06) |

Notes:

- **Inner joins rely on QA.** A fact row with a key that is missing from a dimension drops out of gold without an error. The key-matching check (`qa.silver_orphaned_keys`) is what makes the inner joins safe. The same joins drop the unpublished future periods of `dim_periods`.
- **Filter on the level name, not on an id.** `sbi_1` is the readable name from `control.sector_levels`, so the view follows the *no hardcoded IDs* principle.
- **The view name contains the level.** A finer level means a new view. Alternative for later: one view without the level filter, with `level_name` as a column, and the level chosen in Python as a parameter. Testing 2- and 3-digit levels then becomes a change of one argument.
- **Both session-day counts are in the view** (`session_days` and `session_days_excl_holidays`), so the model and analyses don't join back to silver for the offset. Which one the model uses is decided by the session-day rebuild (see [findings](findings.md#rebuilding-cbss-correction)); the other can then go.
- **Includes *SIC unknown*.** Group 4 sits under the 1st-digit root, so the view returns 21 sectors (A–T + *Unknown*), not 20 (confirmed 2026-11-13). It stays in, in gold and in the model (see [findings](findings.md#where-are-the-zeros)).
- **Keeps the two parts, drops the total.** `A047596` (*Total entities with/without legal pers.*) = `A047597` (*Companies and institutions*) + `A028820` (*Nat. person with sole proprietorship*) in every sector and month (confirmed 2026-11-18, see [findings](findings.md#which-type-is-the-total)). Gold keeps the finest grain it can: the two parts stay as rows, and the total is derived by summing over `type_key`. Summing is safe, because the total row is not in the view. The split by legal form stays available for the model without a second view.
- **The total is excluded by its code (`'A047596'`).** This is a hardcoded value, against the *no hardcoded IDs* principle. The mapping that fixes it exists as `control.type_totals` (see [silver](silver.md#type-mapping-controltype_totals)), but silver and gold do not use it yet. To fix: let the type dimension say which type is the total (an `is_total` flag on `dim_typesofbankruptcies` from `control.type_totals`), and filter gold on that. See the [roadmap](roadmap.md).
- `period_type` and `level_name` are constant in this view. They are kept so the view can later be stacked with other levels.
