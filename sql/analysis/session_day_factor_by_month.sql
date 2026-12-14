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
            dp.tuesdays AS tuesdays,
            dp.wednesdays AS wednesdays,
            dp.tuesday_holidays AS tuesday_holidays,
            dp.wednesday_holidays AS wednesday_holidays
        FROM silver.fact_bankruptcies s
        JOIN silver.dim_periods dp ON s.period_key = dp.period_key
        WHERE type_key IN ('A028820', 'A047597') AND sector_key = 'T001081' AND dp.period_type = 'MM'
        GROUP BY s.period_key, dp.period_type, dp.tuesdays, dp.wednesdays, dp.tuesday_holidays, dp.wednesday_holidays
    )
SELECT 
    ncf.period_key AS period_key,
    ncf.period_type AS period_type,
    ncf.tuesdays AS tuesdays,
    ncf.wednesdays AS wednesdays,
    ncf.tuesday_holidays AS tuesday_holidays,
    ncf.wednesday_holidays AS wednesday_holidays,
    SUM(cf.bankruptcies_companies) / SUM(ncf.bankruptcies_companies) AS correction_factor_companies,
    SUM(cf.bankruptcies_sole) / SUM(ncf.bankruptcies_sole) AS correction_factor_sole,
    SUM(ncf.bankruptcies_companies) as noncorrected_bankruptcies_companies,
    SUM(ncf.bankruptcies_sole) as noncorrected_bankruptcies_sole,
    SUM(cf.bankruptcies_companies) as corrected_bankruptcies_companies,
    SUM(cf.bankruptcies_sole) as corrected_bankruptcies_sole
FROM ncf
INNER JOIN cf ON ncf.period_key = cf.period_key
GROUP BY ncf.period_key, ncf.period_type, ncf.tuesdays, ncf.wednesdays, ncf.tuesday_holidays, ncf.wednesday_holidays
;