CREATE OR REPLACE VIEW analysis.session_day_wednesday_effect_monthly AS
WITH
    a AS (
        SELECT 
            f.period_key,
            dp.tuesdays,
            dp.wednesdays,
            dp.tuesday_holidays,
            dp.wednesday_holidays,
            dp.period_year,
            t.type_title,
            t.type_key,
            SUM(f.bankruptcies) AS total_bankruptcies
        FROM silver.fact_bankruptcies f
        JOIN silver.dim_periods dp ON f.period_key = dp.period_key AND dp.period_type = 'MM' AND dp.period_year IN (SELECT DISTINCT period_year FROM silver.dim_periods WHERE is_published = TRUE and period_type = 'JJ')
        JOIN silver.dim_sectors sl ON f.sector_key = sl.sector_key AND sl.level_group = 0
        JOIN silver.dim_typesofbankruptcies t ON f.type_key = t.type_key AND t.is_total IS NOT TRUE
        GROUP BY f.period_key, dp.period_year, t.type_title, t.type_key, dp.tuesdays, dp.tuesday_holidays, dp.wednesdays, dp.wednesday_holidays
    ),
    b AS(
        SELECT
            period_key,
            tuesdays,
            wednesdays,
            tuesday_holidays,
            wednesday_holidays,
            period_year,
            type_key,
            type_title,
            total_bankruptcies,
            AVG(total_bankruptcies) OVER (PARTITION BY period_year, type_key) AS average_monthly_bankruptcies
        FROM a
    )
SELECT 
    period_key,
    tuesdays,
    wednesdays,
    period_year,
    type_key,
    type_title,
    total_bankruptcies,
    average_monthly_bankruptcies,
    total_bankruptcies / average_monthly_bankruptcies AS ratio_to_average
FROM b
WHERE tuesday_holidays = 0 AND wednesday_holidays = 0