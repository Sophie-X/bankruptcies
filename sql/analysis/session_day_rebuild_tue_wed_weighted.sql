CREATE OR REPLACE VIEW analysis.session_day_rebuild_tue_wed_weighted
AS
WITH 
    p AS (
        SELECT 
            LEFT(period_key, 4)::INTEGER AS year,
            COUNT(*) AS nr_of_months
        FROM analysis.session_day_factor_by_month
        GROUP BY LEFT(period_key, 4)::INTEGER
        HAVING COUNT(*) = 12
    ),
    gaps AS (
        SELECT
            type_title,
            MAX(ratio_to_average) FILTER (WHERE tuesdays = 4 AND wednesdays = 5) / MAX(ratio_to_average) FILTER (WHERE tuesdays = 4 AND wednesdays = 4) AS wednesday_gap_4_tuesdays,
            MAX(ratio_to_average) FILTER (WHERE tuesdays = 5 AND wednesdays = 5) / MAX(ratio_to_average) FILTER (WHERE tuesdays = 5 AND wednesdays = 4) AS wednesday_gap_5_tuesdays,
            MAX(ratio_to_average) FILTER (WHERE tuesdays = 5 AND wednesdays = 5) / MAX(ratio_to_average) FILTER (WHERE tuesdays = 4 AND wednesdays = 5) AS tuesday_gap_5_wednesdays,
            MAX(ratio_to_average) FILTER (WHERE tuesdays = 5 AND wednesdays = 4) / MAX(ratio_to_average) FILTER (WHERE tuesdays = 4 AND wednesdays = 4) AS tuesday_gap_4_wednesdays
        FROM analysis.session_day_wednesday_effect_summary
        GROUP BY type_title
    ),
    factors AS (
        SELECT
            type_title,
            ((wednesday_gap_4_tuesdays + wednesday_gap_5_tuesdays) / 2) - 1 AS average_wednesday_gap,
            ((tuesday_gap_5_wednesdays + tuesday_gap_4_wednesdays) / 2) - 1 AS average_tuesday_gap
        FROM gaps
    ),
    weights AS (
        SELECT
            type_title,
            average_wednesday_gap / average_tuesday_gap AS wednesday_weight,
            1 AS tuesday_weight
        FROM factors
    ),
    weights_side_by_side AS (
        SELECT
            MAX(tuesday_weight) AS tuesday_weight,
            MAX(wednesday_weight) FILTER (WHERE type_title = 'Companies and institutions') AS wednesday_weight_companies,
            MAX(wednesday_weight) FILTER (WHERE type_title = 'Nat. person with sole proprietorship') AS wednesday_weight_sole
        FROM weights
    ),
    session_days AS (
        SELECT
            period_key,
            tuesdays - tuesday_holidays AS tuesdays_excl_holidays,
            wednesdays - wednesday_holidays AS wednesdays_excl_holidays,
            LEFT(period_key, 4)::INTEGER AS year,
            noncorrected_bankruptcies_companies AS noncorrected_bankruptcies_companies_total,
            noncorrected_bankruptcies_sole AS noncorrected_bankruptcies_sole_total,
            corrected_bankruptcies_companies / noncorrected_bankruptcies_companies AS cbs_correction_factor_companies,
            corrected_bankruptcies_sole / noncorrected_bankruptcies_sole AS cbs_correction_factor_sole
        FROM analysis.session_day_factor_by_month
        WHERE LEFT(period_key, 4)::INTEGER IN (SELECT year FROM p)
    ),
    weighted_days AS (
        SELECT 
            period_key,
            year,
            tuesdays_excl_holidays,
            wednesdays_excl_holidays,
            wednesday_weight_companies,
            wednesday_weight_sole,
            tuesday_weight,
            (tuesdays_excl_holidays * tuesday_weight) + (wednesdays_excl_holidays * wednesday_weight_companies) AS weighted_days_companies,
            (tuesdays_excl_holidays * tuesday_weight) + (wednesdays_excl_holidays * wednesday_weight_sole) AS weighted_days_sole,
            noncorrected_bankruptcies_companies_total,
            noncorrected_bankruptcies_sole_total,
            cbs_correction_factor_companies,
            cbs_correction_factor_sole
        FROM session_days
        CROSS JOIN weights_side_by_side 
    ),
    bankruptcies_per_day AS (
        SELECT
            period_key,
            year,
            tuesdays_excl_holidays,
            wednesdays_excl_holidays,
            weighted_days_companies,
            weighted_days_sole,
            noncorrected_bankruptcies_companies_total / weighted_days_companies AS noncorrected_bankruptcies_companies_per_session_day,
            noncorrected_bankruptcies_sole_total / weighted_days_sole AS noncorrected_bankruptcies_sole_per_session_day,
            noncorrected_bankruptcies_companies_total,
            noncorrected_bankruptcies_sole_total,
            cbs_correction_factor_companies,
            cbs_correction_factor_sole
        FROM weighted_days
    ),
    yearly_totals AS (
        SELECT
            period_key,
            tuesdays_excl_holidays,
            wednesdays_excl_holidays,
            weighted_days_companies,
            weighted_days_sole,
            year,
            cbs_correction_factor_companies,
            cbs_correction_factor_sole,
            SUM(noncorrected_bankruptcies_companies_per_session_day) OVER (PARTITION BY year) AS noncorrected_bankruptcies_companies_pace,
            SUM(noncorrected_bankruptcies_sole_per_session_day) OVER (PARTITION BY year) AS noncorrected_bankruptcies_sole_pace,
            SUM(noncorrected_bankruptcies_companies_total) OVER (PARTITION BY year) AS noncorrected_bankruptcies_companies_total,
            SUM(noncorrected_bankruptcies_sole_total) OVER (PARTITION BY year) AS noncorrected_bankruptcies_sole_total
        FROM bankruptcies_per_day
    ),
    standard_days AS (
        SELECT
            period_key,
            tuesdays_excl_holidays,
            wednesdays_excl_holidays,
            weighted_days_companies,
            weighted_days_sole,
            year,
            cbs_correction_factor_companies,
            cbs_correction_factor_sole,
            noncorrected_bankruptcies_companies_total / noncorrected_bankruptcies_companies_pace AS standard_session_days_companies,
            noncorrected_bankruptcies_sole_total / noncorrected_bankruptcies_sole_pace AS standard_session_days_sole
        FROM yearly_totals
    ),
    calculated_factors AS (
        SELECT 
            period_key,
            tuesdays_excl_holidays,
            wednesdays_excl_holidays,
            weighted_days_companies,
            weighted_days_sole,
            year,
            cbs_correction_factor_companies,
            standard_session_days_companies / weighted_days_companies AS calculated_correction_factor_companies,
            cbs_correction_factor_sole,
            standard_session_days_sole / weighted_days_sole AS calculated_correction_factor_sole
        FROM standard_days
    )
SELECT  
    period_key,
    tuesdays_excl_holidays,
    wednesdays_excl_holidays,
    weighted_days_companies,
    weighted_days_sole,
    year,
    cbs_correction_factor_companies,
    calculated_correction_factor_companies,
    cbs_correction_factor_sole,
    calculated_correction_factor_sole,
    cbs_correction_factor_companies - calculated_correction_factor_companies AS difference_cbs_vs_predicted_companies,
    cbs_correction_factor_sole - calculated_correction_factor_sole AS difference_cbs_vs_predicted_sole
FROM calculated_factors
;