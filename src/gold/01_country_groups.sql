-- Gold, step 1: the countries of Morocco's income group and how many of them report each value.
-- Trino, on the Iceberg catalog that holds the Silver tables (Polaris):
--   trino --catalog <catalog> -f src/gold/01_country_groups.sql
-- Reads silver.countries and silver.indicators (contract in src/README.md).

CREATE SCHEMA IF NOT EXISTS gold;

-- Morocco is "Lower middle income" in the World Bank table. The group is today's one,
-- not the group of each year (limit written in the report)
-- CREATE OR REPLACE: Polaris forbids DROP TABLE (no purge), the table is replaced in place
CREATE OR REPLACE TABLE gold.group_countries AS
SELECT country_code, country_name, region
FROM silver.countries
WHERE income_group = (SELECT income_group FROM silver.countries WHERE country_code = 'MAR');

-- coverage: a median over few countries is fragile, so keep the count next to it
-- CREATE OR REPLACE: Polaris forbids DROP TABLE (no purge), the table is replaced in place
CREATE OR REPLACE TABLE gold.group_coverage AS
SELECT i.year, i.indicator_code, count(*) AS n_countries
FROM silver.indicators i
JOIN gold.group_countries g ON g.country_code = i.country_code
GROUP BY i.year, i.indicator_code;

-- checks: 47 countries in the group (Morocco included), 180 rows of coverage (30 years x 6 indicators)
SELECT (SELECT count(*) FROM gold.group_countries) AS group_countries,
       (SELECT count(*) FROM gold.group_coverage)  AS coverage_rows,
       (SELECT min(n_countries) FROM gold.group_coverage) AS min_countries;
