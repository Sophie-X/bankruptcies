CREATE OR REPLACE VIEW analysis.session_day_rebuild_tue_wed_summary_by_tuesdays
AS
SELECT 
    session_days_excl_holidays,
    tuesdays_excl_holidays,
    year,
    AVG(difference_cbs_vs_predicted_companies) AS avg_difference_companies,
    MIN(difference_cbs_vs_predicted_companies) AS min_difference_companies,
    MAX(difference_cbs_vs_predicted_companies) AS max_difference_companies,
    AVG(difference_cbs_vs_predicted_sole) AS avg_difference_sole,
    MIN(difference_cbs_vs_predicted_sole) AS min_difference_sole,
    MAX(difference_cbs_vs_predicted_sole) AS max_difference_sole
FROM analysis.session_day_rebuild_tue_wed
GROUP BY session_days_excl_holidays, tuesdays_excl_holidays, year