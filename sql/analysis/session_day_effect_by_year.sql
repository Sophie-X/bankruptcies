CREATE OR REPLACE VIEW analysis.session_day_effect_by_year AS
    SELECT 
    period_year,
    type_title,
    AVG(total_bankruptcies) FILTER (WHERE session_days = 4) as average_monthly_bankruptcies_4_session_days,
    AVG(total_bankruptcies) FILTER (WHERE session_days = 5) as average_monthly_bankruptcies_5_session_days,
    AVG(total_bankruptcies) FILTER (WHERE session_days = 4) < AVG(total_bankruptcies) FILTER (WHERE session_days = 5) AS average_monthly_bankruptcies_higher_with_5_session_days,
    AVG(total_bankruptcies) FILTER (WHERE session_days = 4) > AVG(total_bankruptcies) FILTER (WHERE session_days = 5) AS average_monthly_bankruptcies_higher_with_4_session_days
    FROM analysis.session_day_effect_monthly
    GROUP BY period_year, type_title
