CREATE OR REPLACE VIEW analysis.session_day_tuesday_effect_by_month AS
 SELECT 
    RIGHT(period_key, 2) AS period_month,
    type_title,
    AVG(ratio_to_average) FILTER (WHERE tuesdays = 4) as avg_ratio_to_average_4_tuesdays,
    COUNT(*) FILTER (WHERE tuesdays = 4) as count_months_4_tuesdays,
    AVG(ratio_to_average) FILTER (WHERE tuesdays = 5) as avg_ratio_to_average_5_tuesdays,
    COUNT(*) FILTER (WHERE tuesdays = 5) as count_months_5_tuesdays,
    (AVG(ratio_to_average) FILTER (WHERE tuesdays = 5) / AVG(ratio_to_average) FILTER (WHERE tuesdays = 4)) - 1 AS difference_in_avg_ratio_to_average_4_and_5_tuesdays
    FROM analysis.session_day_tuesday_effect_monthly
    GROUP BY period_month, type_title
    HAVING (AVG(ratio_to_average) FILTER (WHERE tuesdays = 5)) IS NOT NULL
