# Data source

Provider: CBS StatLine (OData API, through the `cbsodata` package). The ingest loads every table in `TABLE_IDS` (top of `scripts/ingest.py`).

| | `82244ENG` | `83085ENG` |
|---|---|---|
| Content | bankruptcies by type of bankruptcy, sector/branch (SIC 2008) and period | bankruptcies corrected for the number of court session days, national level only (CBS's method: [findings](findings.md#cbss-correction-method)) |
| Role | the model target | the session-day analysis (see [findings](findings.md#court-session-days)) and, later, the national long history |
| Measure | `PronouncedBankruptcies_1`: number of pronounced bankruptcies | `BankruptciesSessionDayCorrected_1` |
| Dimensions | `TypeOfBankruptcy` (3), `SectorBranchesSIC2008` (372), `Periods` (302: months, quarters, years from 2009), plus `CategoryGroups` (116) for the sector hierarchy | `TypeOfBankruptcy` (4, a different list: it also covers natural persons), `Periods` (778, back to 1981). No sector dimension; `CategoryGroups` comes back empty |
| Size | 337,032 fact rows (2026-11-20; 335,916 on 2026-11-06), of which 237,708 monthly on 2026-11-06 | 3,112 fact rows (2026-11-20) |

**Empty cells and zeros (`82244ENG`).** The table's metadata (`DataProperties`) gives `Default: Missing` for the measure, so a cell CBS leaves empty arrives as empty (null), not as 0. The ingest keeps it that way: the facts go from `cbsodata.get_data` to `to_sql` without `fillna` or a type conversion. Checked 2026-12-06: no nulls in `bronze.raw_82244eng_facts` (337,032 rows), so CBS left no cell empty. A 0 is a real zero: 206,024 rows (61%), mostly at the 2- and 3-digit levels (see [findings](findings.md#where-are-the-zeros)).

Each period has a `Status` in the metadata: `Definitief` (final) or provisional. This status drives the incremental load (see [load logic](load-logic.md)).

CBS publishes 17 periods per year: 12 months, 4 quarters and 1 year. That is why 237,708 of the 335,916 rows (≈ 12/17) of `82244ENG` were monthly on 2026-11-06.

The sector hierarchy below applies to `82244ENG` only.

## Sector hierarchy (`CategoryGroups`)

Every sector belongs to exactly one category group. There are 116 groups (ids 0–115). They form a hierarchy that is at most two levels deep (child → root), so a sector's **root group** is "the parent of its group if there is one, otherwise the group itself".

The root groups each represent a different way of listing the sectors:

| Root group (id) | Children (ids) | Meaning | Sectors in it |
|---|---|---|---|
| Total (0) | Total (1) | all sectors | 1 (*A-U All economic activities*, in group 1) |
| **Branches 1st digit (SIC 2008)** (2) | *Main groups 1st digit* (3), *SIC unknown* (4) | the SIC sections | 20 sections A–T (group 3) + 1 *Unknown* (group 4) |
| Branches 2nd digit (SIC 2008) (5) | *Main groups 2nd digit* (6) | 2-digit branches | 85 (group 6) |
| Branches 3rd digit (SIC 2008) (7) | *Main groups 3rd digit* (8) | 3-digit branches | 265 (group 8) |
| Branches 2nd digit by 1st digit (9) | one group per section, *A Agriculture…* to *T Activities of households* (10–29) | navigation only | 0 |
| Branches 3rd digit by 2nd digit (30) | one group per 2-digit branch, *01 Agriculture* to *98 Households producing for own use* (31–115) | navigation only | 0 |

Checked on 2026-11-10 against `parentid` and against the sector lookup (`categorygroupid`): all 372 sectors are in groups 1, 3, 4, 6 and 8. The nested groups (9–29, 30–115) contain **no sectors**, so every branch is listed exactly once and no level double counts. No group is more than one level below its root.

There is no section U in this table: the sections run A–T.

No structural rule (such as "groups without a parent") picks out group 2 on its own: every listing has its own root. The level is therefore recorded as a named setting in `control` (see [sector levels](silver.md#sector-levels)), not derived from the IDs.
