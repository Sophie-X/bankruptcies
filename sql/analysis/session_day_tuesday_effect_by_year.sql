CREATE OR REPLACE VIEW analysis.session_day_tuesday_effect_by_year AS
    SELECT 
    period_year,
    type_title,
    AVG(total_bankruptcies) FILTER (WHERE tuesdays = 4) as average_monthly_bankruptcies_4_tuesdays,
    AVG(total_bankruptcies) FILTER (WHERE tuesdays = 5) as average_monthly_bankruptcies_5_tuesdays,
    AVG(total_bankruptcies) FILTER (WHERE tuesdays = 4) < AVG(total_bankruptcies) FILTER (WHERE tuesdays = 5) AS average_monthly_bankruptcies_higher_with_5_tuesdays,
    AVG(total_bankruptcies) FILTER (WHERE tuesdays = 4) > AVG(total_bankruptcies) FILTER (WHERE tuesdays = 5) AS average_monthly_bankruptcies_higher_with_4_tuesdays
    FROM analysis.session_day_tuesday_effect_monthly
    GROUP BY period_year, type_title
