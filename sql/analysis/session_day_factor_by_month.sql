CREATE OR REPLACE VIEW analysis.session_day_factor_by_month
AS
WITH 
    cf AS (
        SELECT 
            TRIM(period_key) AS period_key,
            SUM(bankruptciessessiondaycorrected_1) FILTER (WHERE TRIM(type_key) = 'A047597') AS bankruptcies_companies,
            SUM(bankruptciessessiondaycorrected_1) FILTER (WHERE TRIM(type_key) = 'A028820') AS bankruptcies_sole
        FROM bronze.raw_83085eng_facts 
        WHERE TRIM(type_key) IN ('A028820', 'A047597') AND bankruptciessessiondaycorrected_1 >= 0
        GROUP BY TRIM(period_key)
    ),
    ncf AS (
        SELECT 
            s.period_key,
            dp.period_type,
            sum(s.bankruptcies) FILTER (WHERE type_key = 'A047597') AS bankruptcies_companies,
            sum(s.bankruptcies) FILTER (WHERE type_key = 'A028820')  AS bankruptcies_sole,
            dp.session_days AS session_days,
            dp.session_days_excl_holidays AS session_days_excl_holidays
        FROM silver.fact_bankruptcies s
        JOIN silver.dim_periods dp ON s.period_key = dp.period_key
        WHERE type_key IN ('A028820', 'A047597') AND sector_key = 'T001081' AND dp.period_type = 'MM'
        GROUP BY s.period_key, dp.period_type, dp.session_days, dp.session_days_excl_holidays
    )
SELECT 
    ncf.period_key,
    ncf.period_type,
    ncf.session_days,
    ncf.session_days_excl_holidays,
    SUM(cf.bankruptcies_companies) / SUM(ncf.bankruptcies_companies) AS correction_factor_companies,
    SUM(cf.bankruptcies_sole) / SUM(ncf.bankruptcies_sole) AS correction_factor_sole,
    SUM(ncf.bankruptcies_companies) as noncorrected_bankruptcies_companies,
    SUM(ncf.bankruptcies_sole) as noncorrected_bankruptcies_sole,
    SUM(cf.bankruptcies_companies) as corrected_bankruptcies_companies,
    SUM(cf.bankruptcies_sole) as corrected_bankruptcies_sole
FROM ncf
INNER JOIN cf ON ncf.period_key = cf.period_key
GROUP BY ncf.period_key, ncf.period_type, ncf.session_days, ncf.session_days_excl_holidays
;