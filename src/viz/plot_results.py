"""Chart of the Gold result: Morocco vs the median of its income group, 1994-2023.

Reads results/morocco_vs_group.csv (Trino export) and writes results/morocco_vs_group.png.
Run from the repository root:  python src/viz/plot_results.py   (needs matplotlib)
"""
import csv
from collections import defaultdict

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

SOURCE = "results/morocco_vs_group.csv"
OUTPUT = "results/morocco_vs_group.png"

# indicator -> (label, unit, True if a lower value is better)
INDICATORS = {
    "NY.GDP.PCAP.CD": ("GDP per capita", "current US$", False),
    "NY.GDP.MKTP.KD.ZG": ("GDP growth", "% per year", False),
    "NE.EXP.GNFS.ZS": ("Exports", "% of GDP", False),
    "FP.CPI.TOTL.ZG": ("Inflation", "% per year", True),
    "SL.UEM.TOTL.ZS": ("Unemployment", "% of labour force", True),
    "SL.UEM.1524.ZS": ("Youth unemployment", "% of labour force 15-24", True),
}

series = defaultdict(list)
with open(SOURCE, newline="", encoding="utf-8") as f:
    for row in csv.DictReader(f):
        series[row["indicator_code"]].append(
            (int(row["year"]), float(row["morocco_value"]),
             float(row["group_median"]), int(row["n_countries"])))

fig, axes = plt.subplots(2, 3, figsize=(15, 8.5), sharex=True)
for ax, (code, (label, unit, lower_better)) in zip(axes.flat, INDICATORS.items()):
    points = sorted(series[code])
    years = [p[0] for p in points]
    morocco = [p[1] for p in points]
    median = [p[2] for p in points]
    better = sum((m < g) if lower_better else (m > g) for _, m, g, _ in points)
    n_min, n_max = min(p[3] for p in points), max(p[3] for p in points)

    ax.fill_between(years, morocco, median, color="#bbbbbb", alpha=0.35, linewidth=0)
    ax.plot(years, median, color="#7a7a7a", linewidth=2, label="Group median")
    ax.plot(years, morocco, color="#c1272d", linewidth=2.4, label="Morocco")
    ax.set_title(f"{label}: Morocco better {better}/{len(points)} years",
                 fontsize=11, loc="left", fontweight="bold")
    ax.set_ylabel(unit, fontsize=9)
    ax.text(0, -0.13 if ax in axes[1] else -0.08,
            f"Median of {n_min if n_min == n_max else f'{n_min}-{n_max}'} countries with data"
            f" ({'lower' if lower_better else 'higher'} is better)",
            transform=ax.transAxes, fontsize=8, color="#555555", va="top")
    ax.grid(axis="y", color="#e5e5e5")
    ax.spines[["top", "right"]].set_visible(False)

axes[0, 0].legend(frameon=False, fontsize=9, loc="upper left")
fig.suptitle("Morocco beats its income group on GDP per capita and inflation every year, "
             "and trails it on unemployment every year",
             fontsize=13, fontweight="bold", x=0.01, ha="left")
fig.text(0.01, 0.005,
         "Source: World Bank, World Development Indicators (CC BY 4.0). Group: the 47 Lower middle "
         "income countries (World Bank classification). Gold layer computed with Trino, 1994-2023.",
         fontsize=8, color="#555555")
fig.tight_layout(rect=(0, 0.02, 1, 0.95))
fig.savefig(OUTPUT, dpi=150)
print(f"wrote {OUTPUT}")
