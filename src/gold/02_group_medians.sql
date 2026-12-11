-- Gold, step 2: median of the income group, per year and indicator.
--   trino --catalog <catalog> -f src/gold/02_group_medians.sql
-- Exact median (not approx_percentile): the middle value, or the mean of the two middle
-- values when the count is even, so that DuckDB can recompute it exactly from the raw files.

-- CREATE OR REPLACE: Polaris forbids DROP TABLE (no purge), the table is replaced in place
CREATE OR REPLACE TABLE gold.group_medians AS
WITH ranked AS (
    SELECT i.year, i.indicator_code, i.value,
           row_number() OVER (PARTITION BY i.year, i.indicator_code ORDER BY i.value) AS rn,
           count(*)     OVER (PARTITION BY i.year, i.indicator_code)                  AS n
    FROM silver.indicators i
    JOIN gold.group_countries g ON g.country_code = i.country_code
)
SELECT year, indicator_code,
       avg(value) AS group_median,
       max(n)     AS n_countries
FROM ranked
WHERE rn IN ((n + 1) / 2, (n + 2) / 2)   -- integer division: one middle row if n is odd, two if even
GROUP BY year, indicator_code;

-- check: 180 rows, and the counts match gold.group_coverage
SELECT count(*) AS median_rows,
       count_if(m.n_countries <> c.n_countries) AS count_mismatches
FROM gold.group_medians m
JOIN gold.group_coverage c ON c.year = m.year AND c.indicator_code = m.indicator_code;
