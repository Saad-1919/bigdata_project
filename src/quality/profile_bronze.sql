-- Data quality profile of the raw World Bank files (Bronze), with DuckDB.
-- Run from the repository root, after src/ingest/download.sh:
--   duckdb < src/quality/profile_bronze.sql
-- Output: results/quality_report.csv (one row per indicator and measure).
-- The Silver job must find the same counts: they are its data quality rules.

-- the country table: a code with an income group is a real country, the others are aggregates
CREATE OR REPLACE TABLE countries AS
SELECT "Country Code" AS country_code, NULLIF("IncomeGroup", '') AS income_group
FROM read_csv('data/raw/countries.csv', header = true, all_varchar = true);

-- the 6 indicator files: 4 metadata lines before the real header, one column per year
CREATE OR REPLACE TABLE raw_wide AS
SELECT *
FROM read_csv(
    ['data/raw/NY.GDP.PCAP.CD.csv', 'data/raw/NY.GDP.MKTP.KD.ZG.csv',
     'data/raw/SL.UEM.TOTL.ZS.csv', 'data/raw/SL.UEM.1524.ZS.csv',
     'data/raw/FP.CPI.TOTL.ZG.csv', 'data/raw/NE.EXP.GNFS.ZS.csv'],
    skip = 4, header = true, all_varchar = true, union_by_name = true);

-- wide -> long, years 1994-2023 only (UNPIVOT drops the empty cells: they are counted below)
CREATE OR REPLACE TABLE raw_long AS
SELECT country_code, indicator_code, CAST(year AS INTEGER) AS year, value
FROM (
    UNPIVOT (SELECT "Country Code" AS country_code, "Indicator Code" AS indicator_code,
                    COLUMNS('^(199[4-9]|20[01][0-9]|202[0-3])$')
             FROM raw_wide)
    ON COLUMNS('^(199[4-9]|20[01][0-9]|202[0-3])$') INTO NAME year VALUE value
)
WHERE NULLIF(value, '') IS NOT NULL;

CREATE OR REPLACE TABLE quality_report AS
WITH files AS (
    SELECT w."Indicator Code" AS indicator_code,
           count(*)                                         AS rows_in_file,
           count(*) FILTER (WHERE c.income_group IS NULL)   AS aggregate_rows,
           count(*) FILTER (WHERE c.income_group IS NOT NULL) AS country_rows
    FROM raw_wide w LEFT JOIN countries c ON c.country_code = w."Country Code"
    GROUP BY 1
), filled AS (
    SELECT l.indicator_code, count(*) AS kept_cells
    FROM raw_long l JOIN countries c USING (country_code)
    WHERE c.income_group IS NOT NULL
    GROUP BY 1
), per_indicator AS (
    SELECT indicator_code, rows_in_file, aggregate_rows, country_rows,
           rows_in_file * 30                AS cells_1994_2023,   -- 30 years per row
           aggregate_rows * 30              AS aggregate_cells,
           country_rows * 30 - kept_cells   AS empty_country_cells,
           kept_cells
    FROM files JOIN filled USING (indicator_code)
), with_total AS (
    SELECT * FROM per_indicator
    UNION ALL  -- row counts are per file, so the total only sums the cells
    SELECT 'ALL', NULL, NULL, NULL, sum(cells_1994_2023), sum(aggregate_cells),
           sum(empty_country_cells), sum(kept_cells)
    FROM per_indicator
)
SELECT indicator_code, measure, n
FROM (UNPIVOT with_total ON rows_in_file, aggregate_rows, country_rows, cells_1994_2023,
                           aggregate_cells, empty_country_cells, kept_cells
      INTO NAME measure VALUE n);

COPY (SELECT * FROM quality_report ORDER BY indicator_code, measure)
TO 'results/quality_report.csv' (HEADER, DELIMITER ',');

SELECT * FROM quality_report WHERE indicator_code = 'ALL' ORDER BY measure;
