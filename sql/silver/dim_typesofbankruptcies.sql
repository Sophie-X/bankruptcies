CREATE OR REPLACE VIEW silver.dim_typesofbankruptcies
AS 
SELECT
    TRIM(d.key)               AS type_key,
    d.title                   AS type_title, 
    d.description             AS type_description,
    c.is_total                AS is_total
FROM bronze.raw_82244eng_typeofbankruptcy d
LEFT JOIN control.type_totals c ON TRIM(d.key) = c.type_key AND c.table_loaded = '82244ENG'