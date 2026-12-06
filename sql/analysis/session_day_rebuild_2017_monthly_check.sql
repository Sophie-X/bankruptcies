CREATE OR REPLACE VIEW analysis.session_day_rebuild_2017_monthly_check
AS
WITH 
    a AS (
        SELECT
            period_key,
            session_days,
            session_days_excl_holidays,
            LEFT(period_key, 4)::INTEGER AS year,
            RIGHT(period_key, 2)::INTEGER AS month,
            noncorrected_bankruptcies_sole,
            corrected_bankruptcies_sole,
            noncorrected_bankruptcies_sole / session_days_excl_holidays AS noncorrected_bankruptcies_sole_per_session_day,
            noncorrected_bankruptcies_sole AS noncorrected_bankruptcies_sole_total,
            corrected_bankruptcies_sole / noncorrected_bankruptcies_sole AS cbs_correction_factor_sole
        FROM analysis.session_day_factor_by_month
        WHERE LEFT(period_key, 4)::INTEGER IN (2017, 2016, 2018)
    ),
    b AS (
        SELECT
            period_key,
            session_days,
            session_days_excl_holidays,
            year,
            month,
            noncorrected_bankruptcies_sole,
            corrected_bankruptcies_sole,
            cbs_correction_factor_sole,
            SUM(noncorrected_bankruptcies_sole_per_session_day) OVER (PARTITION BY year) AS noncorrected_bankruptcies_sole_pace,
            SUM(noncorrected_bankruptcies_sole_total) OVER (PARTITION BY year) AS noncorrected_bankruptcies_sole_total
        FROM a
    ),
    c AS (
        SELECT
            period_key,
            session_days,
            session_days_excl_holidays,
            year,
            month,
            noncorrected_bankruptcies_sole,
            corrected_bankruptcies_sole,
            cbs_correction_factor_sole,
            noncorrected_bankruptcies_sole_total / noncorrected_bankruptcies_sole_pace AS standard_session_days_sole
        FROM b
    ),
    d AS (
        SELECT 
            period_key,
            session_days,
            session_days_excl_holidays,
            year,
            month,
            noncorrected_bankruptcies_sole,
            corrected_bankruptcies_sole,
            cbs_correction_factor_sole,
            standard_session_days_sole / session_days_excl_holidays AS calculated_correction_factor_sole
        FROM c
    ),
    e AS (
        SELECT  
            period_key,
            session_days,
            session_days_excl_holidays,
            year,
            month,
            noncorrected_bankruptcies_sole,
            corrected_bankruptcies_sole,
            calculated_correction_factor_sole,
            cbs_correction_factor_sole,
            cbs_correction_factor_sole - calculated_correction_factor_sole AS difference_cbs_vs_predicted_sole
        FROM d
    )
    SELECT
        month,
        year,
        session_days,
        session_days_excl_holidays,
        noncorrected_bankruptcies_sole,
        corrected_bankruptcies_sole,
        cbs_correction_factor_sole,
        calculated_correction_factor_sole,
        difference_cbs_vs_predicted_sole
    FROM e