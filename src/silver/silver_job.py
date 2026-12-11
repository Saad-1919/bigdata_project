"""Silver layer: clean the World Bank raw files and write two Iceberg tables.

Reads  s3a://<bucket>/bronze/worldbank/*.csv  (Bronze, unchanged World Bank files)
Writes <catalog>.silver.indicators  country_code, year, indicator_code, value
       <catalog>.silver.countries   country_code, country_name, region, income_group

Data quality rules (see README / report):
  1. skip the 4 metadata lines at the top of each file (Data Source, Last Updated Date)
  2. wide -> long: one column per year becomes one row per (country, year, indicator)
  3. keep the years 1994-2023
  4. remove aggregates (World, Arab World, income groups...): they have no income group
     in the country table; the code INX ("Not classified") is absent from it
  5. remove empty values

Run on Onyxia, from the repository root:
  source src/env.sh && python src/silver/silver_job.py
Expected with the 2026-12-10 download: 34140 indicator rows, 217 countries.
"""
import os
import time

from pyspark.sql import SparkSession, functions as F
from pyspark.sql.types import StringType, StructField, StructType

INDICATORS = [
    "NY.GDP.PCAP.CD",
    "NY.GDP.MKTP.KD.ZG",
    "SL.UEM.TOTL.ZS",
    "SL.UEM.1524.ZS",
    "FP.CPI.TOTL.ZG",
    "NE.EXP.GNFS.ZS",
]
FIRST_YEAR, LAST_YEAR = 1994, 2023
# Spark takes the column count from the first line, a 3-field metadata line:
# an explicit wide schema keeps every year column (shorter rows get nulls)
RAW_SCHEMA = StructType([StructField(f"_c{i}", StringType()) for i in range(100)])

BUCKET = os.environ["LAB_BUCKET_NAME"]
BRONZE = os.environ.get("BRONZE_PATH", f"s3a://{BUCKET}/bronze/worldbank")
# "polaris" (REST catalog, read by Trino) or "lab" (Hadoop catalog of the Spark lab, fallback)
CATALOG = os.environ.get("SILVER_CATALOG", "polaris")
ICEBERG_PACKAGE = "org.apache.iceberg:iceberg-spark-runtime-4.1_2.13:1.11.0"


def build_spark():
    builder = (
        SparkSession.builder.appName("bigdata-project-silver")
        .master("local[*]")
        .config("spark.hadoop.fs.s3a.endpoint", f"https://{os.environ['AWS_S3_ENDPOINT']}")
        .config("spark.hadoop.fs.s3a.access.key", os.environ["AWS_ACCESS_KEY_ID"])
        .config("spark.hadoop.fs.s3a.secret.key", os.environ["AWS_SECRET_ACCESS_KEY"])
        .config("spark.hadoop.fs.s3a.session.token", os.environ.get("AWS_SESSION_TOKEN", ""))
        .config("spark.hadoop.fs.s3a.endpoint.region", os.environ.get("AWS_REGION", "us-east-1"))
        .config(
            "spark.hadoop.fs.s3a.aws.credentials.provider",
            "org.apache.hadoop.fs.s3a.TemporaryAWSCredentialsProvider",
        )
        .config("spark.hadoop.fs.s3a.path.style.access", "true")
        .config("spark.hadoop.fs.s3.impl", "org.apache.hadoop.fs.s3a.S3AFileSystem")
        .config("spark.jars.packages", ICEBERG_PACKAGE)
        .config("spark.sql.extensions",
                "org.apache.iceberg.spark.extensions.IcebergSparkSessionExtensions")
        # Hadoop catalog of the Spark lab (fallback)
        .config("spark.sql.catalog.lab", "org.apache.iceberg.spark.SparkCatalog")
        .config("spark.sql.catalog.lab.type", "hadoop")
        .config("spark.sql.catalog.lab.warehouse", f"s3a://{BUCKET}/warehouse")
    )
    if CATALOG == "polaris":
        builder = (
            builder.config("spark.sql.catalog.polaris", "org.apache.iceberg.spark.SparkCatalog")
            .config("spark.sql.catalog.polaris.type", "rest")
            .config("spark.sql.catalog.polaris.uri", f"{os.environ['POLARIS_URI']}/api/catalog")
            .config("spark.sql.catalog.polaris.warehouse", os.environ["POLARIS_CATALOG"])
            .config("spark.sql.catalog.polaris.credential", os.environ["POLARIS_DEV_CREDENTIAL"])
            .config("spark.sql.catalog.polaris.scope", "PRINCIPAL_ROLE:ALL")
            .config("spark.sql.catalog.polaris.io-impl", "org.apache.iceberg.hadoop.HadoopFileIO")
        )
    return builder.getOrCreate()


def read_indicator(spark, code):
    """One raw file -> long format (country_code, year, indicator_code, value), all rows."""
    raw = spark.read.schema(RAW_SCHEMA).option("header", "false").csv(f"{BRONZE}/{code}.csv")
    # rule 1: the real header is the row starting with "Country Name"
    header = raw.filter(F.col("_c0") == "Country Name").first()
    year_cols = [
        (f"_c{i}", int(v)) for i, v in enumerate(header)
        if v is not None and v.isdigit() and FIRST_YEAR <= int(v) <= LAST_YEAR  # rule 3
    ]
    # data rows have a 3-character country code; metadata and header rows do not
    data = raw.filter(F.col("_c1").rlike("^[A-Z0-9]{3}$"))
    # rule 2: wide -> long with stack(n, 'year', column, ...)
    pairs = ", ".join(f"{y}, {c}" for c, y in year_cols)
    return data.select(
        F.col("_c1").alias("country_code"),
        F.lit(code).alias("indicator_code"),
        F.expr(f"stack({len(year_cols)}, {pairs}) as (year, value)"),
    ).select(
        "country_code",
        F.col("year").cast("int").alias("year"),
        "indicator_code",
        F.col("value").cast("double").alias("value"),
    )


def read_countries(spark):
    # 12 SpecialNotes fields span several lines: without multiLine Spark cuts them
    # into fake country rows (278 rows instead of 265)
    raw = (spark.read.option("header", "true").option("multiLine", "true")
           .option("escape", '"').csv(f"{BRONZE}/countries.csv"))
    c = raw.columns  # the first name carries a UTF-8 BOM: select by position
    return raw.select(
        F.col(f"`{c[0]}`").alias("country_code"),
        F.col(f"`{c[4]}`").alias("country_name"),
        F.col(f"`{c[1]}`").alias("region"),
        F.col(f"`{c[2]}`").alias("income_group"),
    )


def main():
    start = time.time()
    spark = build_spark()
    spark.sparkContext.setLogLevel("ERROR")
    print(f"namespace={os.environ.get('KUBERNETES_NAMESPACE')} catalog={CATALOG} bronze={BRONZE}")

    all_rows = None
    for code in INDICATORS:
        df = read_indicator(spark, code)
        all_rows = df if all_rows is None else all_rows.unionByName(df)
    all_rows = all_rows.cache()

    countries_all = read_countries(spark).cache()
    countries = countries_all.filter(F.col("income_group").isNotNull())  # rule 4

    # rule 4: keep real countries only; rule 5: drop empty values
    in_countries = all_rows.join(countries.select("country_code"), "country_code", "inner")
    indicators = in_countries.filter(F.col("value").isNotNull())

    n_cells = all_rows.count()
    n_real = in_countries.count()
    n_out = indicators.count()
    print("--- data quality")
    print(f"cells read (1994-2023, 6 indicators): {n_cells}")
    print(f"removed, aggregates:                  {n_cells - n_real}")
    print(f"removed, empty values:                {n_real - n_out}")
    print(f"silver.indicators rows:               {n_out}")
    print(f"country table rows: {countries_all.count()}, aggregates removed: "
          f"{countries_all.count() - countries.count()}, silver.countries rows: {countries.count()}")
    (indicators.groupBy("indicator_code").count().orderBy("indicator_code").show(truncate=False))

    spark.sql(f"CREATE NAMESPACE IF NOT EXISTS {CATALOG}.silver")
    indicators.writeTo(f"{CATALOG}.silver.indicators").createOrReplace()
    countries.writeTo(f"{CATALOG}.silver.countries").createOrReplace()

    print("--- written")
    spark.sql(f"SELECT count(*) AS n FROM {CATALOG}.silver.indicators").show()
    spark.sql(f"SELECT * FROM {CATALOG}.silver.indicators WHERE country_code = 'MAR' "
              "ORDER BY indicator_code, year LIMIT 5").show(truncate=False)
    print(f"duration: {time.time() - start:.1f} s")
    spark.stop()


if __name__ == "__main__":
    main()
