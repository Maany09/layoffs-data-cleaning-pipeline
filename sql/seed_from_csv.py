"""
Seed layoffs_raw, layoffs_cleaned, and country_lookup from the real repo CSVs.

Usage:
  python sql/seed_from_csv.py            # Seeds SQLite at data/layoffs_live.db (default, instant)
  python sql/seed_from_csv.py --mysql    # Seeds MySQL using .env / MYSQL_* environment variables
"""
import argparse
import csv
import os
import sqlite3
import sys
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "data"
DATASETS_DIR = ROOT / "datasets"
RAW_CSV = (DATASETS_DIR / "layoffs_raw.csv") if (DATASETS_DIR / "layoffs_raw.csv").exists() else (DATA_DIR / "layoffs_raw.csv")
CLEAN_CSV = (DATASETS_DIR / "layoffs_cleaned.csv") if (DATASETS_DIR / "layoffs_cleaned.csv").exists() else (DATA_DIR / "layoffs_cleaned.csv")
SQLITE_DB = DATA_DIR / "layoffs_live.db"

COUNTRY_LOOKUP = [
    ("United States", "United States of America", 39.8, -98.6),
    ("India", "India", 20.6, 78.9),
    ("Netherlands", "Netherlands", 52.1, 5.3),
    ("Sweden", "Sweden", 60.1, 18.6),
    ("Brazil", "Brazil", -14.2, -51.9),
    ("Germany", "Germany", 51.2, 10.5),
    ("United Kingdom", "United Kingdom", 55.4, -3.4),
    ("Canada", "Canada", 56.1, -106.3),
    ("Singapore", "Singapore", 1.35, 103.8),
    ("China", "China", 35.9, 104.2),
    ("Israel", "Israel", 31.0, 34.8),
    ("Indonesia", "Indonesia", -0.8, 113.9),
    ("Australia", "Australia", -25.3, 133.8),
    ("Nigeria", "Nigeria", 9.1, 8.7),
    ("United Arab Emirates", "United Arab Emirates", 23.4, 53.8),
    ("France", "France", 46.2, 2.2),
    ("Hong Kong", "Hong Kong", 22.3, 114.2),
    ("Austria", "Austria", 47.5, 14.6),
    ("Russia", "Russia", 61.5, 105.3),
    ("Kenya", "Kenya", 0.0, 37.9),
    ("Estonia", "Estonia", 58.6, 25.0),
    ("Argentina", "Argentina", -34.6, -58.4),
    ("Senegal", "Senegal", 14.5, -14.5),
    ("Mexico", "Mexico", 23.6, -102.6),
    ("Ireland", "Ireland", 53.4, -8.2),
    ("Finland", "Finland", 61.9, 25.7),
    ("Spain", "Spain", 40.5, -3.7),
    ("Denmark", "Denmark", 56.3, 9.5),
    ("Myanmar", "Myanmar", 21.9, 95.9),
    ("Norway", "Norway", 60.5, 8.5),
    ("Colombia", "Colombia", 4.6, -74.1),
    ("Bulgaria", "Bulgaria", 42.7, 25.5),
    ("Portugal", "Portugal", 39.4, -8.2),
    ("Malaysia", "Malaysia", 4.2, 101.9),
    ("Japan", "Japan", 36.2, 138.3),
    ("Romania", "Romania", 45.9, 24.9),
    ("Seychelles", "Seychelles", -4.7, 55.5),
    ("Switzerland", "Switzerland", 46.8, 8.2),
    ("Lithuania", "Lithuania", 55.2, 23.9),
    ("Thailand", "Thailand", 15.9, 100.9),
    ("New Zealand", "New Zealand", -40.9, 174.9),
    ("Luxembourg", "Luxembourg", 49.8, 6.1),
    ("Chile", "Chile", -35.7, -71.5),
    ("Poland", "Poland", 51.9, 19.1),
    ("Pakistan", "Pakistan", 30.4, 69.3),
    ("Hungary", "Hungary", 47.2, 19.5),
    ("Italy", "Italy", 41.9, 12.6),
    ("Turkey", "Turkey", 38.9, 35.2),
    ("South Korea", "South Korea", 35.9, 127.8),
    ("Vietnam", "Vietnam", 14.1, 108.3),
    ("Egypt", "Egypt", 26.8, 30.8),
]


def load_env_file():
    env_path = ROOT / ".env"
    if not env_path.exists():
        return
    for line in env_path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        os.environ.setdefault(k.strip(), v.strip().strip('"').strip("'"))


def clean_str(val):
    if val is None:
        return None
    s = str(val).strip()
    if s == "" or s.upper() == "NULL":
        return None
    return s


def clean_int(val):
    s = clean_str(val)
    if s is None:
        return None
    return int(round(float(s)))


def clean_float(val):
    s = clean_str(val)
    if s is None:
        return None
    return float(s)


def parse_clean_date(val):
    s = clean_str(val)
    if s is None:
        return None
    for fmt in ("%d-%m-%Y", "%Y-%m-%d", "%m/%d/%Y"):
        try:
            return datetime.strptime(s, fmt).strftime("%Y-%m-%d")
        except ValueError:
            continue
    return None


def read_raw_rows():
    rows = []
    with RAW_CSV.open("r", encoding="utf-8-sig", newline="") as f:
        for r in csv.DictReader(f):
            rows.append((
                clean_str(r.get("company")),
                clean_str(r.get("location")),
                clean_str(r.get("industry")),
                clean_int(r.get("total_laid_off")),
                clean_float(r.get("percentage_laid_off")),
                clean_str(r.get("date")),
                clean_str(r.get("stage")),
                clean_str(r.get("country")),
                clean_float(r.get("funds_raised_millions")),
            ))
    return rows


def read_clean_rows():
    rows = []
    with CLEAN_CSV.open("r", encoding="utf-8-sig", newline="") as f:
        for r in csv.DictReader(f):
            rows.append((
                clean_str(r.get("company")) or "",
                clean_str(r.get("location")),
                clean_str(r.get("industry")),
                clean_int(r.get("total_laid_off")),
                clean_float(r.get("percentage_laid_off")),
                parse_clean_date(r.get("date")),
                clean_str(r.get("stage")),
                clean_str(r.get("country")),
                clean_float(r.get("funds_raised_millions")),
            ))
    return rows


def seed_sqlite(raw_rows, clean_rows):
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    if SQLITE_DB.exists():
        SQLITE_DB.unlink()
    conn = sqlite3.connect(SQLITE_DB)
    cur = conn.cursor()
    cur.executescript("""
        CREATE TABLE layoffs_raw (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          company TEXT, location TEXT, industry TEXT,
          total_laid_off INTEGER, percentage_laid_off REAL,
          date_raw TEXT, stage TEXT, country TEXT, funds_raised_millions REAL
        );
        CREATE TABLE layoffs_cleaned (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          company TEXT NOT NULL, location TEXT, industry TEXT,
          total_laid_off INTEGER, percentage_laid_off REAL,
          date TEXT, stage TEXT, country TEXT, funds_raised_millions REAL
        );
        CREATE INDEX idx_date ON layoffs_cleaned(date);
        CREATE INDEX idx_country ON layoffs_cleaned(country);
        CREATE INDEX idx_industry ON layoffs_cleaned(industry);
        CREATE INDEX idx_stage ON layoffs_cleaned(stage);
        CREATE INDEX idx_company ON layoffs_cleaned(company COLLATE NOCASE);
        CREATE TABLE country_lookup (
          country TEXT PRIMARY KEY,
          atlas TEXT NOT NULL,
          lat REAL NOT NULL,
          lon REAL NOT NULL
        );
    """)
    cur.executemany(
        "INSERT INTO layoffs_raw (company, location, industry, total_laid_off, percentage_laid_off, date_raw, stage, country, funds_raised_millions) VALUES (?,?,?,?,?,?,?,?,?)",
        raw_rows,
    )
    cur.executemany(
        "INSERT INTO layoffs_cleaned (company, location, industry, total_laid_off, percentage_laid_off, date, stage, country, funds_raised_millions) VALUES (?,?,?,?,?,?,?,?,?)",
        clean_rows,
    )
    cur.executemany(
        "INSERT INTO country_lookup (country, atlas, lat, lon) VALUES (?,?,?,?)",
        COUNTRY_LOOKUP,
    )
    conn.commit()
    tot = cur.execute("SELECT SUM(COALESCE(total_laid_off,0)) FROM layoffs_cleaned").fetchone()[0]
    cos = cur.execute("SELECT COUNT(DISTINCT company COLLATE NOCASE) FROM layoffs_cleaned").fetchone()[0]
    conn.close()
    print(f"[SQLite] Seeded {SQLITE_DB}: raw={len(raw_rows)}, cleaned={len(clean_rows)}, total_laid_off={tot}, companies_ci={cos}")


def seed_mysql(raw_rows, clean_rows):
    try:
        import pymysql
    except ImportError:
        print("pymysql is not installed. Run: pip install pymysql", file=sys.stderr)
        sys.exit(1)

    host = os.environ.get("MYSQL_HOST", "127.0.0.1")
    port = int(os.environ.get("MYSQL_PORT", "3306"))
    user = os.environ.get("MYSQL_USER", "root")
    password = os.environ.get("MYSQL_PASSWORD", "")
    db_name = os.environ.get("MYSQL_DATABASE", "world_layoffs")

    conn = pymysql.connect(host=host, port=port, user=user, password=password, autocommit=True)
    cur = conn.cursor()
    ddl = (ROOT / "sql" / "schema_and_views.sql").read_text(encoding="utf-8")
    for stmt in ddl.split(";"):
        s = stmt.strip()
        if s:
            cur.execute(s)
    cur.execute(f"USE `{db_name}`")
    cur.execute("TRUNCATE TABLE layoffs_raw")
    cur.execute("TRUNCATE TABLE layoffs_cleaned")
    cur.execute("DELETE FROM country_lookup")
    cur.executemany(
        "INSERT INTO layoffs_raw (company, location, industry, total_laid_off, percentage_laid_off, date_raw, stage, country, funds_raised_millions) VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s)",
        raw_rows,
    )
    cur.executemany(
        "INSERT INTO layoffs_cleaned (company, location, industry, total_laid_off, percentage_laid_off, date, stage, country, funds_raised_millions) VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s)",
        clean_rows,
    )
    cur.executemany(
        "INSERT INTO country_lookup (country, atlas, lat, lon) VALUES (%s,%s,%s,%s)",
        COUNTRY_LOOKUP,
    )
    cur.execute("SELECT SUM(COALESCE(total_laid_off,0)), COUNT(DISTINCT company) FROM layoffs_cleaned")
    tot, cos = cur.fetchone()
    conn.close()
    print(f"[MySQL] Seeded {db_name}@{host}:{port}: raw={len(raw_rows)}, cleaned={len(clean_rows)}, total_laid_off={tot}, companies_ci={cos}")


def main():
    load_env_file()
    ap = argparse.ArgumentParser()
    ap.add_argument("--mysql", action="store_true", help="Seed MySQL using .env / MYSQL_* variables")
    args = ap.parse_args()
    raw_rows = read_raw_rows()
    clean_rows = read_clean_rows()
    if args.mysql:
        seed_mysql(raw_rows, clean_rows)
    else:
        seed_sqlite(raw_rows, clean_rows)


if __name__ == "__main__":
    main()
