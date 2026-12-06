# Early warning model: specification

> This specification was first committed in [97286d1](https://github.com/Sophie-X/bankruptcies/commit/97286d1) (2026-11-19), before any model ran, so the git history shows that the design came before the results. It is kept unchanged in substance; later additions are listed in the [changelog](../CHANGELOG.md).

Defined and reviewed 2026-11-18; reviewed again, independently, on 2026-11-19 (see [Review log](#review-log)). Nothing is built yet: this section is the specification for the analysis, the feature view and the model in Python. It is committed before any model runs, so the git history shows that the design came before the results. `gold.bankruptcies_monthly_sbi_1` is the source of the target: bankruptcies per sector and month.

## Where this came from

The project started (2026-11-05) as a descriptive question: *which sectors' bankruptcy trends broke at the same time, and which move together?* It had three methods: changepoint detection per sector, a comparison of the break dates (shared shocks or sector-specific problems), and clustering plus lead/lag analysis (which sectors move together, and does one lead?). The results were to be checked against known events: if the method finds them without being told, that is a good sign.

The plan then grew into a forecasting model. Both stay, as phases (see [Phases](#phases)): the analysis answers the original question and feeds the model. The difference matters for testing. A changepoint method is never told where the events are, so checking it against known history is a fair test. A forecasting model that trained on an event cannot be tested on that same event; it can only be tested on events it did not see (see [Testing against known events](#testing-against-known-events)).

## The question

Written as a request from the person who would use the output, a sector risk analyst at a trade credit insurer:

> "Every month, when CBS publishes the bankruptcy figures, I review our exposure per sector. I want to know which sectors will probably have clearly more bankruptcies than normal in the coming months, so I can tighten limits before it happens. A warning about the month we are already in comes too late. I would rather have a few false alarms than miss a real rise, but if half the warnings are wrong I will stop reading them. And one extra bankruptcy in Mining is not news."

## Definition

| | |
|---|---|
| Decision moment | The day CBS publishes month *t* (around the middle of month *t*+1). Anything published before that moment may be used; nothing after. |
| Unit | One sector × one decision month. Starting level `sbi_1` (21 sectors, including *Unknown*; T is reported but not fitted, see [Design choices](#design-choices)); finer levels later. |
| Target | Total bankruptcies in the three months *t*+2 to *t*+4. Decided in mid-November 2026, that is December to February. The start and length of the window are settings, and so are the types included (default: both). |
| Normal | The sector's own bankruptcies **per court session day** over the 12 months up to *t*, skipping months in the COVID support period (see [Design choices](#design-choices)). The number of months and the skipping are settings per level. |
| Event (actual figures) | The window's rate per session day is at least 1.25 × normal **and** the window has at least 3 more bankruptcies than the normal rate would give. Both numbers are placeholders, set per level (see [Evaluation](#evaluation)). |
| Output, per sector | Expected count for the window, an 80% range, the chance of an event, a warning flag and the main driver (the feature that adds most to the predicted ratio to normal). |
| Warning | Switches on when the chance of an event reaches the upper cutoff, and off only when it drops below a lower cutoff. |
| Success | Choices between versions are made in development (see [Evaluation](#evaluation)). On the test period, each version is scored once against the naive baselines, with intervals instead of a significance test: does it catch the **start** of rises in time; does it rank event windows above the rest within each sector (AUROC); at the chosen cutoff, how many events does it catch while at most half of its warnings are wrong; are its chances calibrated (of all windows given about 70%, about 70% turn out to be events); and does the predicted range hold the outcome as often as it says. |

## Design choices

- **Court session days.** Courts usually pronounce bankruptcies on one fixed weekday, mostly Tuesday, so a month has four or five session days: up to 25% difference from the calendar alone, the same size as the event threshold. CBS corrects the national total for this (table `83085NED`), but not the figures per sector, so this project corrects them itself. Session days are known in advance, so using them is no leakage. In a count model they are part of the exposure (offset). First approximation: the number of Tuesdays in the month, minus public holidays. **Check it against CBS's own correction instead of assuming it:** silver holds the uncorrected national total (`sbi_0`) and `83085NED` the corrected one, so their ratio per month is the correction CBS applies. Use the type in `83085NED` that matches this table's population (the table also covers natural persons). If the Tuesday count follows the ratio, it is confirmed; if not, the ratio shows the factor to use.
- **Forecast the count, derive the warning.** One count model (Poisson or negative binomial, all sectors together; in the literature a log-linear count time-series regression on past observations and covariates, see Liboschik, Fokianos & Fried 2017, *Journal of Statistical Software* 82(5), doi:10.18637/jss.v082.i05; built in Python as a negative binomial GLM with offset in `statsmodels`, without the INGARCH feedback on past predictions) gives a full distribution per sector and window. The expected count, the range and the chance of an event are all read from that distribution, so the warning rule can change without retraining. Monte Carlo simulation is not needed for this; it becomes useful only for questions the distribution cannot answer directly (several sectors at once, a total over a portfolio). Scenario analysis ("what if confidence drops like in 2009?") is a different question, possible once the model has indicators.
- **Scale-free features, the normal in the offset.** Sectors differ in size by a factor of a hundred or more (Trade against Mining). In one pooled log-link model, a shared coefficient on a raw count would mean something different in every sector. So:
  - The offset is log(session days in the window) + log(normal rate per session day). The model then predicts the window **as a multiple of normal**, which is exactly what the event definition tests.
  - History enters as ratios, not counts: for example the log of the last three months' rate over the normal.
  - A small constant (a setting) keeps zeros and a zero normal finite.
  - No sector intercepts at first. They are added, with shrinkage, only if calibration per sector shows a need. Pooling works through the shared coefficients: that is how sparse sectors borrow from busy ones.
- **All-zero series are not fitted.** T (*Activities of households*) is 0 in every month, so its sector effect has no finite estimate and the fit does not converge. The rule is general, not a hardcoded sector: a series with no bankruptcies in the training data is not fitted, is predicted as 0, never warns, and is reported separately. Finer levels will have more such series.
- **Dispersion per size group.** The chance of an event is read from the tail of the distribution. A negative binomial with one dispersion for all sectors gets the tails wrong for sectors of very different size. Sectors are grouped by the size of their normal (the group boundaries are a setting, set on development data), with one dispersion per group, or one fit per group if the library allows only one dispersion. Calibration is checked per group.
- **A direct comparator.** A logistic regression on the event itself, with the same features and rows, is scored like the other versions. If it beats the chances derived from the count model on the Brier score, the count model's tail is wrong.
- **A three-month window, not one month.** At `sbi_3` three out of four months are 0, so a single unusual month is mostly noise. One definition for every level keeps the levels comparable, and a quarter lines up with the quarterly business survey. The window starts after the current month, because a warning for the month already under way is not early.
- **Relative and absolute threshold.** The relative part works for large sectors; the absolute minimum stops 0 → 1 from counting as an event in small ones.
- **Normal is recent, not long-run.** A warning means "worse than the last 12 months". During a long high plateau, warnings stop once the plateau is the new normal. That is intended: an early warning reports change.
- **The COVID low is not normal.** With a plain rolling normal, the 2022 normal would rest on the 2021 record low. The rebound to pre-COVID levels would then count as an event in almost every sector: an easy catch for momentum and for the flag ending, which would flatter the main test case. By default the normal therefore skips flagged months: in early 2022 it reaches back to before March 2020. The plain rolling normal is a robustness check, and the first half of 2022 is reported separately.
- **Stable warnings.** A warning that switches on and off every month gets ignored. With two cutoffs (on at the upper one, off below the lower one) a warning stays on until the chance has clearly dropped.
- **Both types by default, companies only as a variant.** A credit insurer is mainly exposed to companies, less to sole proprietorships. Gold keeps the two types apart, so the types in the target are a setting. The companies-only run is one of the robustness checks.
- **COVID support flag.** CBS links the record low of 2021 to government support, while confidence collapsed in 2020 (producer confidence reached its all-time low in April 2020). Without a flag, a model with confidence as a feature learns the wrong sign. The period stays in the data, with a flag; its start and end dates are a setting in `control`, maintained by hand. **The flag only uses what was known at the decision moment:** the feature is "support in force at *t*". An end date announced later, or the flag over the target window, is not used, because the analyst could not have known it.
- **Settings, not constants.** Window start and length, the types in the target, months in the normal and whether it skips flagged months, the smoothing constant for zeros, event thresholds (per level), size-group boundaries, the two warning cutoffs and the share of wrong warnings allowed, the episode gap, the COVID dates, the bootstrap block length and the start of the test period are named settings in `control`, like `sector_levels`. Changing a level or a horizon is then a change of one value.
- **Known limitation: the history is final, the present is provisional.** The incremental load overwrites provisional figures, so the training history only holds final values, while at the decision moment the latest months are provisional. Indicators are revised too: in February 2026 CBS revised all seasonally adjusted producer confidence figures before January 2026 once. The model is trained on figures the analyst did not have at the time. The first plan (2026-11-06) was to keep dated snapshots of every download for this reason. Planned instead: save provisional figures as they arrive, from now on (see the [roadmap](roadmap.md#roadmap)). That builds a real record of revisions and keeps the live test clean.

## Phases

1. **Analysis: the original question.** Changepoints per sector, a comparison of break dates, clustering and lead/lag between sectors. It has two uses:
   - *Descriptive, on all data:* does the method find the known events without being told? Where it disagrees, explaining why is the interesting part.
   - *Input for the model:* leading sectors become candidate features (if construction leads trade, construction's past counts go into trade's row); clusters become groups for pooled models at finer levels; detected breaks are an independent check of the event definition (do events cluster around the breaks?).
   - **Selection happens inside the walk-forward.** A selection made once on 2009–2021 would have seen the development outcomes it is then scored on. So at each yearly refit, leading sectors and clusters are chosen again from the data known at that moment only.
   - **Correct for multiple testing.** With 20 sectors (T excluded) there are 380 ordered pairs, each at several lags. At a 5% level, about 20 pairs look like leaders by chance alone. Leading sectors are selected with a false discovery rate correction (Benjamini–Hochberg).
2. **v1: bankruptcy history and calendar only.** Recent rates as ratios to the normal, the trend, session days (offset), month of year (if seasonality remains after the session-day correction in 2009–2021), the COVID flag and the sector's size group. No leading sectors yet.
3. **v1b: v1 + leading sectors** from phase 1. Kept only if it beats v1.
4. **v2: the better of v1 and v1b + leading indicators** (producer confidence, business survey). Kept only if it beats it (see [Evaluation](#evaluation)).
5. **Finer levels** (`sbi_2`, `sbi_3`), with the best version.
6. **Optional: national long history** (see [Designed for later](#designed-for-later)): the only way to test against 2008.

Each version also gets a logistic comparator with the same features (see [Design choices](#design-choices)).

**What to expect from v1.** On its own history, v1 mostly detects momentum: "it is rising, so it will keep rising". On the window scores it may barely beat the baseline "warn if the latest window was already an event". The episode scores show the difference that matters: that baseline cannot warn at the start of a rise (see [Evaluation](#evaluation)). An honest result either way: the value an analyst would pay for has to come from leading sectors and from v2.

## Evaluation

Every score comes from predictions on data the model did not train on, in time order. Never a random split.

| Period | Target windows | Used for |
|---|---|---|
| Training | everything known at the decision moment | fitting the model |
| Development | windows that end in 2012–2021 | every choice: features (including seasonality and leading sectors), settings, warning cutoffs, v1 vs v1b vs v2 |
| Test | windows that start in January 2022 or later | the final score, once per version, after all choices are fixed |

- **Walk-forward in development.** For each decision month, train on what was known then and predict the next window; then move one month on. To keep it cheap, retrain once a year and use that model for the 12 decision months that follow. The first models are thin: in early 2012 they train on about 18 months.
- **The refit continues through the test period.** Each year the model is refitted on what is known by then, with every setting frozen. Refitting on new data is how the model would run live; changing a setting is not.
- **Gap between training and prediction.** A row's answer is only complete 4 months after its decision month (the window ends at *t*+4). A model used at decision month *T* trains only on rows with decision month *T*−4 or earlier. Without this gap the model trains on bankruptcies that were not known yet.
- **Why these periods.** Development holds the end of the euro-crisis rise (peak in 2013), the long decline after it and the COVID low. Test holds the 2022–2024 rise, the 2024 high and the 2025 decline. The main event in this data is therefore a clean test. A split at 2024 was considered first; it would put the 2022–2023 rise in development, where settings are tuned on it. Windows that start in 2021 and end in 2022 belong to neither set: a natural buffer between the two.
- **Analyses that feed a choice use 2009–2021 only.** This includes the seasonality analysis and the selection of leading sectors (inside the walk-forward, see [Phases](#phases)). Session days are calendar facts known in advance, so their check may use all data.
- **Event thresholds are part of the question, not of the model.** They are set once on 2009–2021 (aiming at a similar share of events per level, around 10–15%), then frozen, and are the same for every version and baseline. The test period is never used to set them.
- **Fair comparison.** v1, v1b, v2, the comparator and the baselines are scored on the same rows, the same events and the same months. If an indicator starts later or has gaps, every version is restricted to the rows the indicator covers.
- **Cutoffs from the analyst's limit.** Per version, in development, the upper cutoff is the one that catches the most events while at most half of the warnings are wrong (the share is a setting). Each version is also reported at the same number of warnings, so that a difference is not just a different cutoff.
- **Baselines.** Same window last year; the normal level (no change); "warn if the latest window was already an event".
- **Episodes: the start of a rise.** Neighbouring windows overlap and the normal moves slowly, so once a rise starts, several windows in a row are events, and "it is already rising" catches them for free. The analyst pays for the start. An **episode** is a run of event windows (by decision month) after at least 4 windows without an event (the gap is a setting). With a gap of 4, the latest complete window at the start of an episode is never an event itself. An episode is **caught** if the warning is on at the decision month of its first event window; the **lead time** is how many months the warning had been on by then (0 = just in time). The target window starts two months after the decision month, so a warning at that month is still early.
- **Scores.** T (always 0) is reported separately: a perfect score there says nothing.

  | What | Score |
  |---|---|
  | Start of a rise | Share of episodes caught; lead time |
  | Warnings, all cutoffs | AUROC, pooled and within sector; area under the precision–recall curve |
  | Warnings, chosen cutoff | Share of real events caught; share of warnings that were wrong |
  | Chances | Brier score, and a calibration table (stated chance vs the share that came true), overall and per size group |
  | Count distribution | Log score of the window count; share of outcomes inside the 80% range (should be about 80%); mean absolute error per sector of the predicted median |

  - *AUROC* is the chance that a window with an event gets a higher chance than a window without one. It is standard in early-warning research, because it does not depend on the cutoff. Pooled over sectors, it also rewards knowing *which* sectors have events more often. The analyst's question is *when*, so the main AUROC is the one **within each sector**, averaged over the sectors that have both events and non-events in the period.
  - *Precision–recall:* events are only 10–15% of windows. AUROC can look good while most warnings are wrong; the precision–recall curve shows the share of warnings that is right.
  - *Count distribution:* the range and the chances are all read from the distribution, so the whole distribution is scored, not only its mean. The error per sector uses the median, because the median is the point forecast that minimises absolute error.
- **Is a difference real? In development.** Choices are made in development, so the formal test runs there. Versions are compared on their Brier score per window.
  - Each version adds features to the one before (v1b and v2 contain v1). For such *nested* models the plain Diebold–Mariano test finds differences too rarely; the Clark–West adjustment corrects this. Non-nested comparisons (count model vs logistic comparator, a model vs a baseline) use the plain Diebold–Mariano test.
  - Neighbouring decision months share two of their three target months, so their errors move together: ten years of development hold only about 40 independent windows per sector. The test therefore uses a variance that allows for overlapping forecasts (HAC), with the small-sample correction of Harvey, Leybourne & Newbold.
  - Sectors also move together: in a given month, the errors of different sectors are not independent. So the test runs on one number per decision month (the loss difference averaged over sectors), and the HAC variance then covers both effects.
  - A version only counts as better if the test says so **and** it is better in most years and most sectors.
- **The test period: intervals, not significance.** The test holds about one cycle (the 2022 rebound, the 2024 high, the 2025 decline): about 19 non-overlapping windows per sector, and sectors that move together. A significance test there has little power, so a difference that is not significant is expected, not a failure. Test scores are reported with **block-bootstrap intervals**: resample blocks of consecutive decision months (block length a setting, around 12 months), all sectors together, so both the overlap and the co-movement are in the interval.
- **Robustness checks.** Do the conclusions hold with other event thresholds (1.15 and 1.4 instead of 1.25), another window length, the plain rolling normal (not skipping the COVID months), without the COVID years, without *Unknown*, and with companies only? They run in development, where they can still change a choice. On the test period they are reported and change nothing. A result that only holds for one setting is not a result.
- **The test is used once.** Changing anything after seeing test scores turns the test into development. The test period is not fully blind (its course is already known), so what keeps it honest is changing nothing after looking.
- **Later: a live test.** Every month the incremental load brings a period no model has seen. Storing each month's predictions and scoring them when the figures arrive gives a test that is truly out of sample.

## Testing against known events

| Event | Period | Where | What it can show |
|---|---|---|---|
| Financial crisis | 2008–2009 | not in the sector data (it starts January 2009) | Only with the national long history (see [Designed for later](#designed-for-later)) |
| Euro crisis | rise 2011–2013, peak 2013 | development | Out-of-sample predictions, but settings are tuned on this period, and the first models train on little data |
| COVID support | 2020–2021 | development | False alarms, not a missed rise: the cause was policy, which no model on this data can foresee |
| End of support, energy crisis, tax repayments | rise 2022–2024 | **test** | The main case: would the model have warned in time, trained only on what was known before? The first half of 2022 is partly a rebound from the support period and is reported separately |
| Decline | 2025 | test | False alarms in a falling market |

Three kinds of check, each valid for something different:

- **Rediscovery** (phase 1, all data): are the known breaks found without being told?
- **Out-of-sample warning** (the model, test period): did it warn before events it did not train or tune on?
- **Long history** (national level): would this approach have seen 2008 coming?

## Designed for later

**Leading indicators (v2)**

| Indicator | Frequency | Sectors | History |
|---|---|---|---|
| Producer confidence | monthly, published near the end of the month itself | manufacturing (section C) and its sub-branches | total since 1985, sub-branches since 1994 |
| Business confidence (COEN survey) | quarterly | business sectors, without banks, insurers and pension funds | since the end of 2008 |

- **Mapping to sectors.** Each sector gets the most specific indicator available: a manufacturing sub-branch, otherwise the survey's sector, otherwise the national figure. *Unknown* and T always get the national figure. The mapping is a small table in `control`, like `sector_levels`.
- **Known from.** Each indicator gets a rule for when it is known. A quarterly value is used only from its publication date, and is then carried forward through the following months.
- **Check first.** CBS announced changes to the business survey from the Q3 2023 results, and the reports up to 2023 and from 2024 link to different tables (`82675NED`, `85612NED`). Check whether the history continues or has to be stitched together.
- **SBI 2025.** Surveys are on the CBS list of statistics that switch to SBI 2025; this bankruptcy table is not (see [known issues](roadmap.md#known-issues--to-check)). The indicator mapping is probably where the transition shows first.

**Finer levels (`sbi_2`, `sbi_3`)**

- **One feature view for all levels,** with `level_name` as a column; the level is chosen in Python.
- **Settings per level:** months in the normal, the event thresholds and the size groups. At `sbi_3` a 12-month normal rests on a few bankruptcies, so it will need a longer normal, or borrowing from the parent section (pooled model; the clusters from phase 1 are an alternative grouping). Features as ratios to the normal keep one pooled model usable across branches of very different size.
- **The parent section column** (see [sector levels](silver.md#sector-levels)) is needed for pooled models and for giving branches their section's indicator. It comes before the finer levels.
- **Finer levels can only win through the bankruptcy history.** The indicators are never finer than the survey's sectors. The fair test: added up per section, does `sbi_2` beat the section model (allow for CBS's confidentiality rounding)? And does it show where inside a section a rise comes from? (For example, the 2024 rise in construction came mostly from specialised construction.)

**What a risk analyst would also want**

- **Rates, not only counts.** Is the risk per company rising, or are there just more companies? CBS publishes bankruptcies per 100,000 businesses per sector, and the number of businesses per sector. A rate target, or the number of businesses as exposure, separates the two.
- **Company size.** A count treats a one-person company and a large employer the same. CBS publishes bankruptcies by company age and number of employees.
- **Companies only:** see [Design choices](#design-choices).

**National long history (the 2008 test)**

- CBS's session-day-corrected bankruptcy series (`83085NED`) starts in January 1981, at national level only; producer confidence (total) starts in 1985. A national model, walk-forward tested on 2001–2003 and 2008–2009, is the only way to ask whether this approach would have seen 2008 coming.
- Check its scope first: the table also covers private persons, so it is not the same population as `82244ENG`.

## Related work (to write)

A short section on how others build and judge early warning systems, so the choices above rest on more than this project. Starting points:

- Kaminsky, Lizondo & Reinhart (1998), *Leading indicators of currency crises*: the signals approach and the noise-to-signal ratio.
- Drehmann & Juselius (2014), *Evaluating early warning indicators of banking crises: Satisfying policy requirements*: AUROC as the score that does not depend on the cutoff.
- Diebold & Mariano (1995), *Comparing predictive accuracy*; Harvey, Leybourne & Newbold (1997) for the small-sample correction.
- Clark & McCracken (2001), *Tests of equal forecast accuracy and encompassing for nested models*: why Diebold–Mariano is too strict for nested models; Clark & West (2007), *Approximately normal tests for equal predictive accuracy in nested models*: the adjustment used here.
- Benjamini & Hochberg (1995), *Controlling the false discovery rate*: the multiple-testing correction for the lead/lag selection.
- Models of aggregate business failure rates: to find.

## Review log

**2026-11-18: first review** against the original intentions, an analyst's needs and academic standards: test period moved to 2022, analysis phase restored, evaluation extended.

**2026-11-19: second, independent review** (as a senior data scientist). All points adopted:

1. **No choice is scored on the data it was made with.** Leading sectors and clusters are selected inside the walk-forward, with a correction for multiple testing; the seasonality decision uses 2009–2021 only.
2. **Scores for the start of a rise.** Episodes and lead time next to the window scores, because overlapping windows let momentum catch the middle of a rise for free.
3. **The test period gets intervals, not a significance test.** It holds about one cycle; block-bootstrap intervals over decision months, all sectors together.
4. **Tests that fit the comparisons.** Clark–West for nested versions; the test runs on the loss difference averaged over sectors per month, so co-moving sectors are not counted as independent.
5. **Scale-free features.** The normal is in the offset, history enters as ratios; all-zero series (T) are not fitted.
6. **Calibrated tails.** Dispersion per size group, and a logistic regression on the event as a comparator.
7. **COVID.** The normal skips flagged months; the flag only uses what was known at the decision moment.
8. **Scores that match the analyst.** AUROC within sector, precision–recall, the cutoff set by "at most half of the warnings wrong", and the whole count distribution scored.
9. **Clear rules.** The refit continues through the test with settings frozen; robustness checks run in development.
10. **Order of work.** Session days checked against CBS's own correction; event share and baselines come before phase 1, and v1 without leading sectors comes first.
