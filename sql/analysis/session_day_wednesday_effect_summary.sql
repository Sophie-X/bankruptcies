CREATE OR REPLACE VIEW analysis.session_day_wednesday_effect_summary AS
SELECT
    tuesdays,
    wednesdays,
    type_title,
    AVG(ratio_to_average) AS ratio_to_average,
    COUNT(*) AS total_months
FROM analysis.session_day_wednesday_effect_monthly
GROUP BY tuesdays, wednesdays, type_key, type_title