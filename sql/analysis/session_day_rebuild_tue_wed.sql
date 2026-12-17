CREATE OR REPLACE VIEW analysis.session_day_rebuild_tue_wed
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
    session_days AS (
        SELECT
            period_key,
            (tuesdays + wednesdays) AS session_days,
            tuesdays - tuesday_holidays AS tuesdays_excl_holidays,
            wednesdays - wednesday_holidays AS wednesdays_excl_holidays,
            (tuesdays + wednesdays) - (tuesday_holidays + wednesday_holidays) AS session_days_excl_holidays,
            LEFT(period_key, 4)::INTEGER AS year,
            noncorrected_bankruptcies_companies AS noncorrected_bankruptcies_companies_total,
            noncorrected_bankruptcies_sole AS noncorrected_bankruptcies_sole_total,
            corrected_bankruptcies_companies / noncorrected_bankruptcies_companies AS cbs_correction_factor_companies,
            corrected_bankruptcies_sole / noncorrected_bankruptcies_sole AS cbs_correction_factor_sole
        FROM analysis.session_day_factor_by_month
        WHERE LEFT(period_key, 4)::INTEGER IN (SELECT year FROM p)
    ),
    a AS (
        SELECT
            period_key,
            tuesdays_excl_holidays,
            wednesdays_excl_holidays,
            session_days,
            session_days_excl_holidays,
            year,
            noncorrected_bankruptcies_companies_total / session_days_excl_holidays AS noncorrected_bankruptcies_companies_per_session_day,
            noncorrected_bankruptcies_sole_total / session_days_excl_holidays AS noncorrected_bankruptcies_sole_per_session_day,
            noncorrected_bankruptcies_companies_total,
            noncorrected_bankruptcies_sole_total,
            cbs_correction_factor_companies,
            cbs_correction_factor_sole
        FROM session_days
    ),
    b AS (
        SELECT
            period_key,
            tuesdays_excl_holidays,
            wednesdays_excl_holidays,
            session_days,
            session_days_excl_holidays,
            year,
            cbs_correction_factor_companies,
            cbs_correction_factor_sole,
            SUM(noncorrected_bankruptcies_companies_per_session_day) OVER (PARTITION BY year) AS noncorrected_bankruptcies_companies_pace,
            SUM(noncorrected_bankruptcies_sole_per_session_day) OVER (PARTITION BY year) AS noncorrected_bankruptcies_sole_pace,
            SUM(noncorrected_bankruptcies_companies_total) OVER (PARTITION BY year) AS noncorrected_bankruptcies_companies_total,
            SUM(noncorrected_bankruptcies_sole_total) OVER (PARTITION BY year) AS noncorrected_bankruptcies_sole_total
        FROM a
    ),
    c AS (
        SELECT
            period_key,
            tuesdays_excl_holidays,
            wednesdays_excl_holidays,
            session_days,
            session_days_excl_holidays,
            year,
            cbs_correction_factor_companies,
            cbs_correction_factor_sole,
            noncorrected_bankruptcies_companies_total / noncorrected_bankruptcies_companies_pace AS standard_session_days_companies,
            noncorrected_bankruptcies_sole_total / noncorrected_bankruptcies_sole_pace AS standard_session_days_sole
        FROM b
    ),
    d AS (
        SELECT 
            period_key,
            tuesdays_excl_holidays,
            wednesdays_excl_holidays,
            session_days,
            session_days_excl_holidays,
            year,
            cbs_correction_factor_companies,
            standard_session_days_companies / session_days_excl_holidays AS calculated_correction_factor_companies,
            cbs_correction_factor_sole,
            standard_session_days_sole / session_days_excl_holidays AS calculated_correction_factor_sole
        FROM c
    )
SELECT  
    period_key,
    tuesdays_excl_holidays,
    wednesdays_excl_holidays,
    session_days,
    session_days_excl_holidays,
    year,
    cbs_correction_factor_companies,
    calculated_correction_factor_companies,
    cbs_correction_factor_sole,
    calculated_correction_factor_sole,
    cbs_correction_factor_companies - calculated_correction_factor_companies AS difference_cbs_vs_predicted_companies,
    cbs_correction_factor_sole - calculated_correction_factor_sole AS difference_cbs_vs_predicted_sole
FROM d
;