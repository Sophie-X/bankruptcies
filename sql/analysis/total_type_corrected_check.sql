CREATE SCHEMA IF NOT EXISTS qa;
CREATE OR REPLACE VIEW analysis.total_type_corrected_check
AS
WITH t AS (SELECT
    period_key,
	SUM(bankruptciessessiondaycorrected_1) FILTER (WHERE type_key = 'T001243') AS total_candidate,
    SUM(bankruptciessessiondaycorrected_1) FILTER (WHERE type_key != 'T001243') AS sum_of_parts
    FROM bronze.raw_83085eng_facts
    GROUP BY period_key)
SELECT 
	period_key,
    total_candidate - sum_of_parts AS difference
    FROM t
    WHERE total_candidate - sum_of_parts IS DISTINCT FROM 0
;