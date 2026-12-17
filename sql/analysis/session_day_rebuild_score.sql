CREATE OR REPLACE VIEW analysis.session_day_rebuild_score
AS
SELECT
    version,
    type,
    count(*) AS months,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ABS(pct_diff)) AS median_abs_pct_diff,
    COUNT(*) FILTER (WHERE ABS(pct_diff) <= 0.05)::numeric / count(*) AS share_within_5pct,
    AVG(pct_diff) AS bias,
    AVG(pct_diff) - (1.96 * STDDEV_SAMP(pct_diff)) as loa_lower, 
    AVG(pct_diff) + (1.96 * STDDEV_SAMP(pct_diff)) as loa_upper,
    COUNT(*) FILTER (WHERE ABS(pct_diff) > 0.05) AS months_outside_5pct,
    COUNT(*) FILTER (WHERE ABS(pct_diff) > 0.05 AND tuesday_holidays + wednesday_holidays > 0 ) AS holiday_months_outside_5pct
FROM analysis.session_day_rebuild_comparison
GROUP BY version, type