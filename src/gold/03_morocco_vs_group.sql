-- Gold, step 3: the final table, Morocco against the median of its income group.
--   trino --catalog <catalog> -f src/gold/03_morocco_vs_group.sql
-- gap = Morocco - group median. Higher is better for growth, GDP per capita and exports,
-- lower is better for unemployment and inflation.

-- CREATE OR REPLACE: Polaris forbids DROP TABLE (no purge), the table is replaced in place
CREATE OR REPLACE TABLE gold.morocco_vs_group AS
SELECT m.year,
       m.indicator_code,
       m.value                     AS morocco_value,
       g.group_median,
       m.value - g.group_median    AS gap,
       g.n_countries
FROM silver.indicators m
JOIN gold.group_medians g ON g.year = m.year AND g.indicator_code = m.indicator_code
WHERE m.country_code = 'MAR';

-- the answer, per indicator: in how many years Morocco did better than the group median
SELECT indicator_code,
       count(*) AS years,
       count_if(CASE WHEN indicator_code IN ('SL.UEM.TOTL.ZS', 'SL.UEM.1524.ZS', 'FP.CPI.TOTL.ZG')
                     THEN gap < 0 ELSE gap > 0 END) AS years_better,
       round(avg(gap), 2) AS mean_gap
FROM gold.morocco_vs_group
GROUP BY indicator_code
ORDER BY indicator_code;
