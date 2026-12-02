CREATE TABLE IF NOT EXISTS control.public_holidays (
    day integer NOT NULL,
    month integer NOT NULL,
    holiday_name text NOT NULL,
    start_year integer NOT NULL,
    end_year integer NOT NULL,
    is_lustrum boolean NOT NULL default false,
    PRIMARY KEY (day, month, start_year)
);
INSERT INTO control.public_holidays
    (day, month, holiday_name, start_year, end_year, is_lustrum)
    VALUES
    (1,1,'New Years Day', 1970, 9999, false),
    (27,4,'Kings Day', 2014, 9999, false),
    (30,4,'Queens Day', 1970, 2013, false),
    (5,5,'Liberation Day', 1970, 9999, true),
    (25,12,'Christmas Day', 1970, 9999, false),
    (26,12,'Boxing Day', 1970, 9999, false)
ON CONFLICT (day, month, start_year) DO UPDATE SET 
    holiday_name = EXCLUDED.holiday_name,
    end_year = EXCLUDED.end_year,
    is_lustrum = EXCLUDED.is_lustrum
;