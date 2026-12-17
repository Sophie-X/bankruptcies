CREATE OR REPLACE VIEW analysis.session_day_tuesday_effect_summary AS
SELECT
    tuesdays,
    type_title,
    AVG(ratio_to_average) AS ratio_to_average,
    COUNT(*) AS total_months
FROM analysis.session_day_tuesday_effect_monthly
GROUP BY tuesdays, type_key, type_title