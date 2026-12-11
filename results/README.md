# Results
![Morocco vs the median of its income group, 1994-2023](morocco_vs_group.png)

Between 1994 and 2023, Morocco compared with the median of the 47 *Lower middle income* countries (Gold table `gold.morocco_vs_group`, export `morocco_vs_group.csv`):

| Indicator | Years Morocco did better (of 30) | Mean gap (Morocco - median) |
|---|---|---|
| GDP per capita (current US$) | 30 | +1,301 $ |
| Inflation (%, lower is better) | 30 | -3.96 points |
| Exports (% of GDP) | 19 | +2.92 points |
| GDP growth (%) | 13 | -0.41 point |
| Unemployment (%, lower is better) | 0 | +5.22 points |
| Youth unemployment 15-24 (%, lower is better) | 0 | +9.25 points |

Morocco is richer per head than the median of its group and keeps inflation lower every year, but its unemployment, and above all youth unemployment, is higher every year. Exports overtook the median from 2012 on (42% of GDP against 23% in 2023). Growth stays close to the median.
The result was recomputed independently with DuckDB from the raw files: 180 rows out of 180 identical (`verification.md`).

Limits: the group is the World Bank's current classification, applied to all years; a median covers 31 to 47 countries depending on the year and indicator (count kept in the `n_countries` column).
