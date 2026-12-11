-- Independent check of the Gold result, with DuckDB only (no Spark, no Trino).
-- It recomputes, from the raw World Bank CSV files, Morocco's value and the median
-- of its income group for every indicator and year, then compares them with the
-- Trino export results/morocco_vs_group.csv.
-- Run from the repository root, after src/ingest/download.sh:
--   duckdb < src/verify/verify_duckdb.sql
-- Output: results/verification.csv (one row per indicator and year, with both values).

-- real countries only: a code with an income group (the 48 aggregates have none)
CREATE OR REPLACE TABLE v_countries AS
SELECT "Country Code" AS country_code, NULLIF("IncomeGroup", '') AS income_group
FROM read_csv('data/raw/countries.csv', header = true, all_varchar = true);

CREATE OR REPLACE TABLE v_wide AS
SELECT *
FROM read_csv(
    ['data/raw/NY.GDP.PCAP.CD.csv', 'data/raw/NY.GDP.MKTP.KD.ZG.csv',
     'data/raw/SL.UEM.TOTL.ZS.csv', 'data/raw/SL.UEM.1524.ZS.csv',
     'data/raw/FP.CPI.TOTL.ZG.csv', 'data/raw/NE.EXP.GNFS.ZS.csv'],
    skip = 4, header = true, all_varchar = true, union_by_name = true);

CREATE OR REPLACE TABLE v_long AS
SELECT country_code, indicator_code, CAST(year AS INTEGER) AS year, CAST(value AS DOUBLE) AS value
FROM (
    UNPIVOT (SELECT "Country Code" AS country_code, "Indicator Code" AS indicator_code,
                    COLUMNS('^(199[4-9]|20[01][0-9]|202[0-3])$')
             FROM v_wide)
    ON COLUMNS('^(199[4-9]|20[01][0-9]|202[0-3])$') INTO NAME year VALUE value
)
WHERE NULLIF(value, '') IS NOT NULL;

-- the group of Morocco, then DuckDB's own median() (Trino used a row_number window)
CREATE OR REPLACE TABLE v_recomputed AS
WITH grp AS (
    SELECT country_code FROM v_countries
    WHERE income_group = (SELECT income_group FROM v_countries WHERE country_code = 'MAR')
)
SELECT l.indicator_code, l.year,
       max(l.value) FILTER (WHERE l.country_code = 'MAR') AS morocco_value,
       median(l.value)                                    AS group_median,
       count(*)                                           AS n_countries
FROM v_long l JOIN grp USING (country_code)
GROUP BY 1, 2;

CREATE OR REPLACE TABLE v_trino AS
SELECT * FROM read_csv('results/morocco_vs_group.csv', header = true);

CREATE OR REPLACE TABLE verification AS
SELECT t.indicator_code, t.year,
       t.group_median AS trino_median, d.group_median AS duckdb_median,
       abs(t.group_median - d.group_median)   AS median_diff,
       abs(t.morocco_value - d.morocco_value) AS morocco_diff,
       t.n_countries = d.n_countries          AS same_n_countries
FROM v_trino t FULL JOIN v_recomputed d USING (indicator_code, year)
ORDER BY 1, 2;

COPY verification TO 'results/verification.csv' (HEADER);

-- expected: 180 rows, 180 matched, 0 mismatches
SELECT count(*)                                                    AS rows_compared,
       count(trino_median) FILTER (WHERE duckdb_median IS NOT NULL) AS matched,
       count(*) FILTER (WHERE median_diff > 1e-9 OR morocco_diff > 1e-9
                           OR NOT same_n_countries
                           OR trino_median IS NULL OR duckdb_median IS NULL) AS mismatches,
       max(median_diff)                                            AS max_median_diff
FROM verification;
