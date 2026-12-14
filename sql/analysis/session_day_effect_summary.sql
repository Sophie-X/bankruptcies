CREATE OR REPLACE VIEW analysis.session_day_effect_summary AS
WITH
    a AS (
        SELECT 
            f.period_key,
            dp.tuesdays,
            EXTRACT(YEAR FROM dp.period_start_date) AS period_year,
            t.type_title,
            SUM(f.bankruptcies) AS total_bankruptcies
        FROM silver.fact_bankruptcies f
        JOIN silver.dim_periods dp ON f.period_key = dp.period_key AND dp.tuesday_holidays = 0 AND dp.period_type = 'MM' AND EXTRACT(YEAR FROM dp.period_start_date) IN (SELECT DISTINCT EXTRACT(YEAR FROM period_start_date) FROM silver.dim_periods WHERE is_published = TRUE and period_type = 'JJ')
        JOIN silver.dim_sectors sl ON f.sector_key = sl.sector_key AND sl.level_group = 0
        JOIN silver.dim_typesofbankruptcies t ON f.type_key = t.type_key AND t.is_total IS NOT TRUE
        GROUP BY f.period_key, EXTRACT(YEAR FROM dp.period_start_date), t.type_title, dp.tuesdays
    ),
    b AS(
        SELECT
            period_key,
            tuesdays,
            period_year,
            type_title,
            total_bankruptcies,
            AVG(total_bankruptcies) OVER (PARTITION BY period_year, type_title) AS average_monthly_bankruptcies
        FROM a
    ), 
    c AS (
        SELECT 
            period_key,
            tuesdays,
            period_year,
            type_title,
            total_bankruptcies,
            total_bankruptcies / average_monthly_bankruptcies AS ratio_to_average
        FROM b
    )
SELECT
    tuesdays,
    type_title,
    AVG(ratio_to_average) AS ratio_to_average,
    COUNT(*) AS total_months
FROM c
GROUP BY tuesdays, type_title