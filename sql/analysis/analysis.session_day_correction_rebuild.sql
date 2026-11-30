CREATE OR REPLACE VIEW analysis.session_day_correction_rebuild
AS
WITH 
    m AS (
        period_key,
        noncorrected_bankruptcies_companies / session_days AS bankruptcies_companies_per_session_day,
        noncorrected_bankruptcies_sole / session_days AS bankruptcies_sole_per_session_day
        FROM analysis.session_day_factor_by_month
    ),
    c AS (
        period_key,
        bankruptcies_companies_per_session_day,
        bankruptcies_sole_per_session_day,
        PARTITION OVER AS yearly_total 
        FROM m
    )
SELECT 
    period_key,
    period_type,
    session_days,
    correction_factor_companies,
    AS predicted_correction_factor_companies,
    correction_factor_sole,
    AS predicted_correction_factor_sole,
    noncorrected_bankruptcies_companies,
    noncorrected_bankruptcies_sole,
    corrected_bankruptcies_companies,
    corrected_bankruptcies_sole
    FROM analysis.session_day_factor_by_month