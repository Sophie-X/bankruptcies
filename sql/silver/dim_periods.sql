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
    g AS (
        SELECT
            session_date,
            COUNT(*) FILTER (WHERE EXTRACT(isodow FROM session_date) = 2)                                               AS tuesdays,
            COUNT(*) FILTER (WHERE EXTRACT(isodow FROM session_date) = 3)                                               AS wednesdays,
            COUNT(*) FILTER (WHERE ph.holiday_name IS NOT NULL AND EXTRACT(isodow FROM session_date) = 2)               AS tuesday_holidays,
            COUNT(*) FILTER (WHERE ph.holiday_name IS NOT NULL AND EXTRACT(isodow FROM session_date) = 3)               AS wednesday_holidays
        FROM GENERATE_SERIES((SELECT MIN(period_start_date) from ped), DATE_TRUNC('year', (SELECT MAX(period_end_date) from ped)) + interval '2 year' - interval '1 day', interval '1 day') AS session_date
        LEFT JOIN control.public_holidays ph
        ON EXTRACT(DAY FROM session_date) = ph.day AND EXTRACT(MONTH FROM session_date) = ph.month AND EXTRACT(YEAR FROM session_date) BETWEEN ph.start_year AND ph.end_year AND (ph.is_lustrum = FALSE OR (ph.is_lustrum = TRUE AND EXTRACT(YEAR FROM session_date) % 5 = 0))
        GROUP BY session_date
    ),
    s AS (
        SELECT
            EXTRACT(YEAR FROM session_date)::text || 'MM' || LPAD(EXTRACT(MONTH FROM session_date)::text, 2, '0')       AS period_key, 
            'MM'                                                                                                        AS period_type,
            DATE_TRUNC('month', session_date)::date                                                                     AS period_start_date,
            DATE_TRUNC('month', session_date)::date + interval '1 month' - interval '1 day'                             AS period_end_date,
            SUM(tuesdays)                                                                                               AS tuesdays,
            SUM(wednesdays)                                                                                              AS wednesdays,
            SUM(tuesday_holidays)                                                                                       AS tuesday_holidays,
            SUM(wednesday_holidays)                                                                                       AS wednesday_holidays
        FROM g
        GROUP BY period_key, period_type, period_start_date, period_end_date
    ),
    kw AS (
        SELECT
            EXTRACT(YEAR FROM session_date)::text || 'KW' || LPAD(EXTRACT(QUARTER FROM session_date)::text, 2, '0')     AS period_key, 
            'KW'                                                                                                             AS period_type,
            DATE_TRUNC('quarter', session_date)::date                                                                   AS period_start_date,  
            DATE_TRUNC('quarter', session_date)::date + interval '3 months' - interval '1 day'                          AS period_end_date,
            SUM(tuesdays)                                                                                               AS tuesdays,
            SUM(wednesdays)                                                                                              AS wednesdays,
            SUM(tuesday_holidays)                                                                                       AS tuesday_holidays,
            SUM(wednesday_holidays)                                                                                       AS wednesday_holidays
        FROM g
        GROUP BY period_key, period_type, period_start_date, period_end_date
    ),
    jj AS (
        SELECT
            EXTRACT(YEAR FROM session_date)::text || 'JJ00'                                                            AS period_key, 
            'JJ'                                                                                                            AS period_type,
            DATE_TRUNC('year', session_date)::date                                                                     AS period_start_date, 
            DATE_TRUNC('year', session_date)::date + interval '1 year' - interval '1 day'                             AS period_end_date, 
           SUM(tuesdays)                                                                                               AS tuesdays,
            SUM(wednesdays)                                                                                              AS wednesdays,
            SUM(tuesday_holidays)                                                                                       AS tuesday_holidays,
            SUM(wednesday_holidays)                                                                                       AS wednesday_holidays
        FROM g
        GROUP BY period_key, period_type, period_start_date, period_end_date
    ),
    sped AS(
        SELECT
            s.period_key,
            s.period_type,
            s.period_start_date,
            s.period_end_date,  
            s.tuesdays,
            s.wednesdays,              
            s.tuesday_holidays,
            s.wednesday_holidays         
        FROM s
        UNION ALL
        SELECT
            kw.period_key,
            kw.period_type,
            kw.period_start_date,
            kw.period_end_date,  
            kw.tuesdays,
            kw.wednesdays,              
            kw.tuesday_holidays,
            kw.wednesday_holidays               
        FROM kw
        UNION ALL
        SELECT
            jj.period_key,
            jj.period_type,
            jj.period_start_date,
            jj.period_end_date,  
            jj.tuesdays,
            jj.wednesdays,              
            jj.tuesday_holidays,
            jj.wednesday_holidays   
        FROM jj
    )
SELECT
    sped.period_key                                                                         AS period_key,                                                              
    sped.period_type                                                                        AS period_type,                                                          
    sped.period_start_date                                                                  AS period_start_date,
    sped.period_end_date::date                                                              AS period_end_date,
    ped.period_status                                                                       AS period_status,
        COALESCE(ped.is_provisional, true)                                                  AS is_provisional,
    ped.period_title                                                                        AS period_title,
    sped.tuesdays                                                                           AS tuesdays,
    sped.wednesdays                                                                         AS wednesdays,              
    sped.tuesday_holidays                                                                   AS tuesday_holidays,
    sped.wednesday_holidays                                                                 AS wednesday_holidays,
    ped.period_key IS NOT NULL                                                              AS is_published,
    EXTRACT(YEAR FROM sped.period_start_date)::INTEGER                                      AS period_year
FROM sped
LEFT JOIN ped on sped.period_key = ped.period_key;