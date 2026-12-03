CREATE OR REPLACE VIEW analysis.session_day_effect_summary AS
WITH
    a AS (
        SELECT 
            f.period_key,
            dp.session_days,
            EXTRACT(YEAR FROM dp.period_start_date) AS period_year,
            t.type_title,
            SUM(f.bankruptcies) AS total_bankruptcies
        FROM silver.fact_bankruptcies f
        JOIN silver.dim_periods dp ON f.period_key = dp.period_key AND dp.holidays = 0 AND dp.period_type = 'MM' AND EXTRACT(YEAR FROM dp.period_start_date) IN (SELECT DISTINCT EXTRACT(YEAR FROM period_start_date) FROM silver.dim_periods WHERE is_published = TRUE and period_type = 'JJ')
        JOIN silver.dim_sectors sl ON f.sector_key = sl.sector_key AND sl.level_group = 0
        JOIN silver.dim_typesofbankruptcies t ON f.type_key = t.type_key AND t.type_key IS DISTINCT FROM 'A047596' 
        GROUP BY f.period_key, period_year, t.type_title, session_days
    ),
    b AS(
        SELECT
            period_key,
            session_days,
            period_year,
            type_title,
            total_bankruptcies,
            AVG(total_bankruptcies) OVER (PARTITION BY period_year, type_title) AS average_monthly_bankruptcies
        FROM a
    ), 
    c AS (
        SELECT 
            period_key,
            session_days,
            period_year,
            type_title,
            total_bankruptcies,
            total_bankruptcies / average_monthly_bankruptcies AS ratio_to_average
        FROM b
    )
SELECT
    session_days,
    type_title,
    AVG(ratio_to_average) AS ratio_to_average,
    COUNT(*) AS total_months
FROM c
GROUP BY session_days, type_title