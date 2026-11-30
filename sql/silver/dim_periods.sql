CREATE OR REPLACE VIEW silver.dim_periods
AS 
WITH 
	p AS (
	    SELECT 
            TRIM(key) AS period_key,
            RIGHT(LEFT(TRIM(key), 6), 2)::text AS period_type,
            title AS period_title
	    FROM bronze.raw_82244eng_periods
	),
    pt AS (
        SELECT
            p.period_key,
            p.period_type,
            CASE
                WHEN p.period_type = 'MM'        THEN make_date(left(p.period_key, 4)::int, right(p.period_key, 2)::int,1)
                WHEN p.period_type = 'KW'        THEN make_date(left(p.period_key, 4)::int, (right(p.period_key, 2)::int * 3) - 2, 1)
                WHEN p.period_type = 'JJ'        THEN make_date(left(p.period_key, 4)::int, 1, 1)
            END                                                                     AS period_start_date,
            lp.status                                                               AS period_status,
            COALESCE(lp.status <> 'Definitief', true)                               AS is_provisional,
            p.period_title                                                          AS period_title
        FROM p
        LEFT JOIN control.load_periods lp
        ON trim(lp.period_key) = p.period_key AND lp.table_loaded = '82244ENG'
    ),
    ped AS (
        SELECT
            pt.period_key,
            pt.period_type,
            pt.period_start_date,
            CASE
                WHEN pt.period_type = 'MM'        THEN pt.period_start_date + interval '1 month' - interval '1 day'
                WHEN pt.period_type = 'KW'        THEN pt.period_start_date + interval '3 month' - interval '1 day'
                WHEN pt.period_type = 'JJ'        THEN pt.period_start_date + interval '1 year' - interval '1 day'
            END::date                             AS period_end_date,
            pt.period_status,
            pt.is_provisional,
            pt.period_title
        FROM pt
    ),
    s AS (
        SELECT
            DATE_TRUNC('month', session_date)::date     AS first_of_month,
            count(*)                                    AS nr_of_tuesdays
        FROM GENERATE_SERIES((SELECT MIN(period_start_date) from ped), (SELECT MAX(period_end_date) from ped), interval '1 day') AS session_date
        WHERE EXTRACT(isodow FROM session_date) = 2
        GROUP BY first_of_month
    ),
    sped AS(
        SELECT
            ped.period_key,
            ped.period_type,
            ped.period_start_date,
            ped.period_end_date,
            ped.period_status,
            ped.is_provisional,
            ped.period_title,
            SUM(s.nr_of_tuesdays)               AS nr_of_tuesdays
        FROM ped
        LEFT JOIN s on s.first_of_month >= ped.period_start_date AND s.first_of_month <= ped.period_end_date
        GROUP BY ped.period_key, ped.period_type, ped.period_start_date, ped.period_end_date, ped.period_status, ped.is_provisional, ped.period_title
    )
SELECT
    sped.period_key                              AS period_key,                                                              
    sped.period_type                             AS period_type,                                                          
    sped.period_start_date                       AS period_start_date,
    sped.period_end_date                         AS period_end_date,
    sped.period_status                           AS period_status,
    sped.is_provisional                          AS is_provisional,
    sped.period_title                            AS period_title,
    sped.nr_of_tuesdays                          AS session_days
FROM sped
