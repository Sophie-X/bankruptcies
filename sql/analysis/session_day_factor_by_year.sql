CREATE OR REPLACE VIEW analysis.session_day_factor_by_year
AS
SELECT 
    LEFT(period_key, 4) AS year, 
    session_days, 
    AVG(correction_factor_companies) AS avg_companies, 
    MIN(correction_factor_companies) AS min_companies, 
    MAX(correction_factor_companies) AS max_companies,
    AVG(correction_factor_sole) AS avg_sole, 
    MIN(correction_factor_sole) AS min_sole, 
    MAX(correction_factor_sole) AS max_sole,
    SUM(noncorrected_bankruptcies_companies) AS noncorrected_bankruptcies_companies,
    SUM(noncorrected_bankruptcies_sole) AS noncorrected_bankruptcies_sole,
    SUM(corrected_bankruptcies_companies) as corrected_bankruptcies_companies,
    SUM(corrected_bankruptcies_sole) as corrected_bankruptcies_sole
FROM analysis.session_day_factor_by_month
WHERE period_type = 'MM'
GROUP BY session_days, period_type, year
ORDER BY year;