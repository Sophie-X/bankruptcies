CREATE OR REPLACE VIEW analysis.session_day_rebuild_comparison
AS
WITH 
    proportional AS (
        SELECT 
            period_key, 
            year, 
            'proportional' AS version, 
            cbs_correction_factor_companies,
            calculated_correction_factor_companies,
            cbs_correction_factor_sole,
            calculated_correction_factor_sole,
            difference_cbs_vs_predicted_companies,
            difference_cbs_vs_predicted_sole
        FROM analysis.session_day_rebuild_proportional 
    ),
    holidays AS (
        SELECT 
            period_key, 
            year, 
            'holidays' AS version, 
            cbs_correction_factor_companies,
            calculated_correction_factor_companies,
            cbs_correction_factor_sole,
            calculated_correction_factor_sole,
            difference_cbs_vs_predicted_companies,
            difference_cbs_vs_predicted_sole
        FROM analysis.session_day_rebuild_holidays 
    ),
    tue_wed AS (
        SELECT 
            period_key, 
            year, 
            'tue_wed' AS version, 
            cbs_correction_factor_companies,
            calculated_correction_factor_companies,
            cbs_correction_factor_sole,
            calculated_correction_factor_sole,
            difference_cbs_vs_predicted_companies,
            difference_cbs_vs_predicted_sole
        FROM analysis.session_day_rebuild_tue_wed
    ),
    weighted AS (
        SELECT 
            period_key, 
            year, 
            'tue_wed_weighted' AS version, 
            cbs_correction_factor_companies,
            calculated_correction_factor_companies,
            cbs_correction_factor_sole,
            calculated_correction_factor_sole,
            difference_cbs_vs_predicted_companies,
            difference_cbs_vs_predicted_sole
        FROM analysis.session_day_rebuild_tue_wed_weighted
    ),
    uncorrected AS (
       SELECT 
            period_key, 
            year, 
            'uncorrected' AS version, 
            cbs_correction_factor_companies,
            1 AS calculated_correction_factor_companies,
            cbs_correction_factor_sole,
            1 AS calculated_correction_factor_sole
        FROM analysis.session_day_rebuild_holidays 
    ),
    combination AS (
        SELECT 
            period_key, 
            year, 
            version, 
            cbs_correction_factor_companies,
            calculated_correction_factor_companies,
            cbs_correction_factor_sole,
            calculated_correction_factor_sole
        FROM proportional 
        UNION ALL
        SELECT
            period_key, 
            year, 
            version, 
            cbs_correction_factor_companies,
            calculated_correction_factor_companies,
            cbs_correction_factor_sole,
            calculated_correction_factor_sole
        FROM holidays
        UNION ALL
        SELECT
            period_key, 
            year, 
            version, 
            cbs_correction_factor_companies,
            calculated_correction_factor_companies,
            cbs_correction_factor_sole,
            calculated_correction_factor_sole
        FROM tue_wed
        UNION ALL
        SELECT
            period_key, 
            year, 
            version, 
            cbs_correction_factor_companies,
            calculated_correction_factor_companies,
            cbs_correction_factor_sole,
            calculated_correction_factor_sole
        FROM weighted
        UNION ALL
        SELECT
            period_key, 
            year, 
            version, 
            cbs_correction_factor_companies,
            calculated_correction_factor_companies,
            cbs_correction_factor_sole,
            calculated_correction_factor_sole
        FROM uncorrected)
SELECT 
    r.period_key, 
    year, 
    version,
    type,
    cbs_factor,
    calculated_factor,
    (cbs_factor - calculated_factor) / cbs_factor AS pct_diff,
    tuesday_holidays,
    wednesday_holidays
FROM combination r
LEFT JOIN analysis.session_day_factor_by_month p ON p.period_key = r.period_key
CROSS JOIN LATERAL (
    VALUES
        ('companies', r.cbs_correction_factor_companies, r.calculated_correction_factor_companies),
        ('sole', r.cbs_correction_factor_sole, r.calculated_correction_factor_sole)
    ) 
AS t(type, cbs_factor, calculated_factor)