"""
FastAPI live backend for Global Tech Layoffs (2020-2023).
Queries real SQL rows from MySQL (when DB_MODE=mysql in .env) or SQLite (default: data/layoffs_live.db).
"""
import math
import os
import sqlite3
from pathlib import Path
from typing import Optional

from fastapi import FastAPI, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "data"
FRONTEND_DIR = ROOT / "frontend"
SQLITE_DB = DATA_DIR / "layoffs_live.db"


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


load_env_file()
DB_MODE = os.environ.get("DB_MODE", "sqlite").strip().lower()


def query_all(sql_sqlite: str, sql_mysql: str, params=()):
    """Execute a parameterized SELECT against the active SQL engine and return list[dict]."""
    if DB_MODE == "mysql":
        import pymysql
        conn = pymysql.connect(
            host=os.environ.get("MYSQL_HOST", "127.0.0.1"),
            port=int(os.environ.get("MYSQL_PORT", "3306")),
            user=os.environ.get("MYSQL_USER", "root"),
            password=os.environ.get("MYSQL_PASSWORD", ""),
            database=os.environ.get("MYSQL_DATABASE", "world_layoffs"),
            cursorclass=pymysql.cursors.DictCursor,
        )
        try:
            with conn.cursor() as cur:
                cur.execute(sql_mysql, params)
                return list(cur.fetchall())
        finally:
            conn.close()
    else:
        conn = sqlite3.connect(SQLITE_DB)
        conn.row_factory = sqlite3.Row
        try:
            cur = conn.execute(sql_sqlite, params)
            return [dict(r) for r in cur.fetchall()]
        finally:
            conn.close()


_COMPANY_CACHE = {"key": None, "rows": None}


def company_summary_rows():
    """Return one row per company (case-insensitive, matching MySQL utf8mb4_0900_ai_ci) with layoff-weighted primary country/industry/stage.
    Preserves NULL total_laid_off when all events for a company lack headcount.
    Cached per (DB_MODE, sqlite db mtime) to avoid redundant full-table CTE scans on each endpoint call."""
    cache_key = (DB_MODE, SQLITE_DB.stat().st_mtime_ns if (DB_MODE != "mysql" and SQLITE_DB.exists()) else None)
    if DB_MODE != "mysql" and _COMPANY_CACHE["key"] == cache_key and _COMPANY_CACHE["rows"] is not None:
        return _COMPANY_CACHE["rows"]

    sql_sqlite = """
        WITH norm AS (
            SELECT
                LOWER(company) AS comp_key,
                company,
                location,
                industry,
                stage,
                country,
                total_laid_off,
                percentage_laid_off,
                funds_raised_millions
            FROM layoffs_cleaned
            WHERE company IS NOT NULL
        ),
        ranked_country AS (
            SELECT comp_key, country,
                   ROW_NUMBER() OVER (
                       PARTITION BY comp_key
                       ORDER BY SUM(COALESCE(total_laid_off, 0)) DESC, COUNT(*) DESC, country ASC
                   ) AS rn
            FROM norm
            WHERE country IS NOT NULL AND country <> ''
            GROUP BY comp_key, country
        ),
        ranked_meta AS (
            SELECT comp_key, industry, stage,
                   ROW_NUMBER() OVER (
                       PARTITION BY comp_key
                       ORDER BY SUM(COALESCE(total_laid_off, 0)) DESC, COUNT(*) DESC
                   ) AS rn
            FROM norm
            GROUP BY comp_key, industry, stage
        ),
        agg AS (
            SELECT
                comp_key,
                MIN(company) AS company,
                SUM(total_laid_off) AS total,
                COUNT(*) AS events,
                MAX(funds_raised_millions) AS funds,
                AVG(percentage_laid_off) AS avg_pct,
                MAX(percentage_laid_off) AS max_pct
            FROM norm
            GROUP BY comp_key
        )
        SELECT a.company, a.total, a.events, rm.industry, rc.country, rm.stage, a.funds, a.avg_pct, a.max_pct
        FROM agg a
        LEFT JOIN ranked_country rc ON rc.comp_key = a.comp_key AND rc.rn = 1
        LEFT JOIN ranked_meta rm ON rm.comp_key = a.comp_key AND rm.rn = 1
    """
    rows = query_all(sql_sqlite, "SELECT * FROM vw_company_summary")
    if DB_MODE != "mysql":
        _COMPANY_CACHE["key"] = cache_key
        _COMPANY_CACHE["rows"] = rows
    return rows


app = FastAPI(title="Global Tech Layoffs Live API", version="1.0.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["GET"],
    allow_headers=["*"],
)


@app.middleware("http")
async def add_cache_header(request, call_next):
    response = await call_next(request)
    if request.url.path.startswith("/api/"):
        response.headers["Cache-Control"] = "no-store"
    return response


@app.get("/api/health")
def api_health():
    cleaned = query_all("SELECT COUNT(*) AS cnt FROM layoffs_cleaned", "SELECT COUNT(*) AS cnt FROM layoffs_cleaned")[0]["cnt"]
    raw = query_all("SELECT COUNT(*) AS cnt FROM layoffs_raw", "SELECT COUNT(*) AS cnt FROM layoffs_raw")[0]["cnt"]
    return {"status": "ok", "engine": DB_MODE, "raw_records": int(raw), "cleaned_records": int(cleaned)}


@app.get("/api/meta")
def api_meta():
    m = query_all(
        """
        SELECT
            SUM(COALESCE(total_laid_off, 0)) AS total_laid_off,
            COUNT(DISTINCT company COLLATE NOCASE) AS companies,
            COUNT(DISTINCT company) AS companies_cs,
            COUNT(DISTINCT country) AS countries,
            COUNT(DISTINCT industry) AS industries,
            MIN(date) AS date_min,
            MAX(date) AS date_max,
            COUNT(*) AS records
        FROM layoffs_cleaned
        """,
        """
        SELECT
            SUM(COALESCE(total_laid_off, 0)) AS total_laid_off,
            COUNT(DISTINCT company) AS companies,
            COUNT(DISTINCT BINARY company) AS companies_cs,
            COUNT(DISTINCT country) AS countries,
            COUNT(DISTINCT industry) AS industries,
            DATE_FORMAT(MIN(`date`), '%Y-%m-%d') AS date_min,
            DATE_FORMAT(MAX(`date`), '%Y-%m-%d') AS date_max,
            COUNT(*) AS records
        FROM layoffs_cleaned
        """,
    )[0]
    raw_cnt = query_all("SELECT COUNT(*) AS cnt FROM layoffs_raw", "SELECT COUNT(*) AS cnt FROM layoffs_raw")[0]["cnt"]
    return {
        "total_laid_off": int(m["total_laid_off"] or 0),
        "companies": int(m["companies"] or 0),
        "companies_cs": int(m["companies_cs"] or 0),
        "countries": int(m["countries"] or 0),
        "industries": int(m["industries"] or 0),
        "date_min": str(m["date_min"] or ""),
        "date_max": str(m["date_max"] or ""),
        "records": int(m["records"] or 0),
        "raw_records": int(raw_cnt or 0),
        "engine": DB_MODE,
    }


@app.get("/api/cleaning-demo")
def api_cleaning_demo():
    raw_yahoo = query_all(
        "SELECT company, location, total_laid_off, date_raw FROM layoffs_raw WHERE company = 'Yahoo' LIMIT 2",
        "SELECT company, location, total_laid_off, date_raw FROM layoffs_raw WHERE company = 'Yahoo' LIMIT 2",
    )
    raw_bolt = query_all(
        "SELECT company, location, total_laid_off, date_raw FROM layoffs_raw WHERE company = 'Bolt' AND location = 'Lagos' LIMIT 1",
        "SELECT company, location, total_laid_off, date_raw FROM layoffs_raw WHERE company = 'Bolt' AND location = 'Lagos' LIMIT 1",
    )
    raw_sp = query_all(
        "SELECT company, location, total_laid_off, date_raw FROM layoffs_raw WHERE company = 'Springlane' LIMIT 1",
        "SELECT company, location, total_laid_off, date_raw FROM layoffs_raw WHERE company = 'Springlane' LIMIT 1",
    )

    cln_yahoo = query_all(
        "SELECT company, location, total_laid_off, date FROM layoffs_cleaned WHERE company = 'Yahoo' LIMIT 1",
        "SELECT company, location, total_laid_off, DATE_FORMAT(`date`, '%Y-%m-%d') AS date FROM layoffs_cleaned WHERE company = 'Yahoo' LIMIT 1",
    )
    cln_bolt = query_all(
        "SELECT company, location, total_laid_off, date FROM layoffs_cleaned WHERE company = 'Bolt' AND location = 'Lagos' LIMIT 1",
        "SELECT company, location, total_laid_off, DATE_FORMAT(`date`, '%Y-%m-%d') AS date FROM layoffs_cleaned WHERE company = 'Bolt' AND location = 'Lagos' LIMIT 1",
    )
    cln_sp = query_all(
        "SELECT company, location, total_laid_off, date FROM layoffs_cleaned WHERE company = 'Springlane' LIMIT 1",
        "SELECT company, location, total_laid_off, DATE_FORMAT(`date`, '%Y-%m-%d') AS date FROM layoffs_cleaned WHERE company = 'Springlane' LIMIT 1",
    )

    def fmt_iso_date(s):
        if not s:
            return "NULL"
        return s

    raw_rows = []
    for r in raw_yahoo:
        raw_rows.append([r["company"], r["location"] or "", str(r["total_laid_off"]) if r["total_laid_off"] is not None else "NULL", r["date_raw"] or "", "exact duplicate row, appears twice"])
    for r in raw_bolt:
        raw_rows.append([r["company"], r["location"] or "", str(r["total_laid_off"]) if r["total_laid_off"] is not None else "NULL", r["date_raw"] or "", "date format mixed with other rows"])
    for r in raw_sp:
        raw_rows.append([r["company"], r["location"] or "", str(r["total_laid_off"]) if r["total_laid_off"] is not None else "NULL", r["date_raw"] or "", "diacritic / encoding normalized"])

    clean_rows = []
    for r in cln_yahoo:
        clean_rows.append([r["company"], r["location"] or "", str(r["total_laid_off"]) if r["total_laid_off"] is not None else "NULL", fmt_iso_date(r["date"]), "duplicate removed, one row kept"])
    for r in cln_bolt:
        clean_rows.append([r["company"], r["location"] or "", str(r["total_laid_off"]) if r["total_laid_off"] is not None else "NULL", fmt_iso_date(r["date"]), "every date normalized to ISO DATE"])
    for r in cln_sp:
        clean_rows.append([r["company"], r["location"] or "", str(r["total_laid_off"]) if r["total_laid_off"] is not None else "NULL", fmt_iso_date(r["date"]), "location standardized to ASCII"])

    return {
        "raw": {
            "label": "Raw data, before cleaning (live from layoffs_raw)",
            "rows": raw_rows,
            "cap": "Real rows queried directly from layoffs_raw: duplicate Yahoo entries, raw US date formatting, and accented Springlane location",
        },
        "clean": {
            "label": "Cleaned data, after the pipeline (live from layoffs_cleaned)",
            "rows": clean_rows,
            "cap": "The exact same records after deduplication, date standardization, and location cleanup in the SQL pipeline",
        },
    }


@app.get("/api/countries")
def api_countries():
    rows = query_all(
        """
        SELECT
            c.country,
            COALESCE(l.atlas, c.country) AS atlas,
            SUM(c.total_laid_off) AS total,
            COUNT(DISTINCT c.company COLLATE NOCASE) AS companies,
            COALESCE(l.lat, 0) AS lat,
            COALESCE(l.lon, 0) AS lon
        FROM layoffs_cleaned c
        LEFT JOIN country_lookup l ON l.country = c.country
        WHERE c.country IS NOT NULL AND c.country <> ''
        GROUP BY c.country, l.atlas, l.lat, l.lon
        ORDER BY COALESCE(SUM(c.total_laid_off), -1) DESC, companies DESC, c.country ASC
        """,
        """
        SELECT
            c.country,
            COALESCE(l.atlas, c.country) AS atlas,
            SUM(c.total_laid_off) AS total,
            COUNT(DISTINCT c.company) AS companies,
            COALESCE(l.lat, 0) AS lat,
            COALESCE(l.lon, 0) AS lon
        FROM layoffs_cleaned c
        LEFT JOIN country_lookup l ON l.country = c.country
        WHERE c.country IS NOT NULL AND c.country <> ''
        GROUP BY c.country, l.atlas, l.lat, l.lon
        ORDER BY COALESCE(SUM(c.total_laid_off), -1) DESC, companies DESC, c.country ASC
        """,
    )
    return [
        {
            "country": r["country"],
            "atlas": r["atlas"],
            "total": int(r["total"]) if r["total"] is not None else None,
            "companies": int(r["companies"] or 0),
            "lat": float(r["lat"]),
            "lon": float(r["lon"]),
        }
        for r in rows
    ]


@app.get("/api/timeline/monthly")
def api_monthly(year: Optional[int] = Query(default=None)):
    if year is not None:
        rows = query_all(
            """
            SELECT substr(date, 1, 7) AS label, SUM(COALESCE(total_laid_off, 0)) AS total
            FROM layoffs_cleaned
            WHERE date IS NOT NULL AND substr(date, 1, 4) = ?
            GROUP BY substr(date, 1, 7)
            ORDER BY label
            """,
            """
            SELECT DATE_FORMAT(`date`, '%%Y-%%m') AS label, SUM(COALESCE(total_laid_off, 0)) AS total
            FROM layoffs_cleaned
            WHERE `date` IS NOT NULL AND YEAR(`date`) = %s
            GROUP BY DATE_FORMAT(`date`, '%%Y-%%m')
            ORDER BY label
            """,
            (str(year) if DB_MODE != "mysql" else year,),
        )
    else:
        rows = query_all(
            """
            SELECT substr(date, 1, 7) AS label, SUM(COALESCE(total_laid_off, 0)) AS total
            FROM layoffs_cleaned
            WHERE date IS NOT NULL
            GROUP BY substr(date, 1, 7)
            ORDER BY label
            """,
            "SELECT label, total FROM vw_monthly_layoffs ORDER BY label",
        )
    by_month = {r["label"]: int(r["total"] or 0) for r in rows}
    if not by_month:
        return []
    first_lbl = min(by_month.keys())
    last_lbl = max(by_month.keys())
    if year is not None:
        start_y, start_m = year, 1
        end_y, end_m = year, 12
    else:
        start_y, start_m = int(first_lbl[:4]), int(first_lbl[5:7])
        end_y, end_m = int(last_lbl[:4]), int(last_lbl[5:7])

    running = 0
    out = []
    cy, cm = start_y, start_m
    while (cy, cm) <= (end_y, end_m):
        lbl = f"{cy:04d}-{cm:02d}"
        t = by_month.get(lbl, 0)
        running += t
        out.append({"label": lbl, "total": t, "rolling_total": running})
        cm += 1
        if cm > 12:
            cm = 1
            cy += 1
    return out


@app.get("/api/timeline/yearly")
def api_yearly():
    rows = query_all(
        """
        SELECT
            CAST(substr(date, 1, 4) AS INTEGER) AS year,
            SUM(COALESCE(total_laid_off, 0)) AS total,
            COUNT(DISTINCT CASE WHEN total_laid_off > 0 THEN LOWER(company) END) AS companies,
            MAX(date) AS max_date
        FROM layoffs_cleaned
        WHERE date IS NOT NULL
        GROUP BY year
        ORDER BY year
        """,
        """
        SELECT
            YEAR(`date`) AS year,
            SUM(COALESCE(total_laid_off, 0)) AS total,
            COUNT(DISTINCT CASE WHEN total_laid_off > 0 THEN company END) AS companies,
            DATE_FORMAT(MAX(`date`), '%Y-%m-%d') AS max_date
        FROM layoffs_cleaned
        WHERE `date` IS NOT NULL
        GROUP BY YEAR(`date`)
        ORDER BY year
        """,
    )
    out = []
    prev = None
    for r in rows:
        t = int(r["total"] or 0)
        cos_cnt = int(r["companies"] or 0)
        diff = (t - prev) if prev is not None else None
        gp = round((diff / prev) * 100.0, 2) if (prev and prev > 0) else None
        yr = int(r["year"])
        max_d = str(r["max_date"] or "")
        is_partial = bool(max_d and max_d < f"{yr:04d}-12-01")
        out.append({"year": yr, "total": t, "companies": cos_cnt, "prev_year": prev, "diff": diff, "growth_pct": gp, "is_partial_year": is_partial, "max_date": max_d})
        prev = t
    return out


@app.get("/api/industries")
def api_industries(sort: str = Query(default="total")):
    """Company-equal-weighted industry averages (matching Task 5 industry_risk in /api/analytics)."""
    rows = query_all(
        """
        WITH co AS (
            SELECT LOWER(company) AS comp_key, industry,
                   SUM(total_laid_off) AS total_layoffs,
                   AVG(percentage_laid_off) AS avg_pct
            FROM layoffs_cleaned
            WHERE company IS NOT NULL AND industry IS NOT NULL AND industry <> ''
            GROUP BY LOWER(company), industry
        )
        SELECT
            industry,
            SUM(COALESCE(total_layoffs, 0)) AS total,
            COUNT(*) AS companies,
            ROUND(AVG(avg_pct) * 100, 1) AS avg_pct
        FROM co
        GROUP BY industry
        """,
        """
        WITH co AS (
            SELECT company, industry,
                   SUM(total_laid_off) AS total_layoffs,
                   AVG(percentage_laid_off) AS avg_pct
            FROM layoffs_cleaned
            WHERE company IS NOT NULL AND industry IS NOT NULL AND industry <> ''
            GROUP BY company, industry
        )
        SELECT
            industry,
            SUM(COALESCE(total_layoffs, 0)) AS total,
            COUNT(*) AS companies,
            ROUND(AVG(avg_pct) * 100, 1) AS avg_pct
        FROM co
        GROUP BY industry
        """,
    )
    items = [
        {
            "industry": r["industry"],
            "total": int(r["total"] or 0),
            "companies": int(r["companies"] or 0),
            "avg_pct": float(r["avg_pct"]) if r["avg_pct"] is not None else None,
        }
        for r in rows
    ]
    if sort == "pct":
        items.sort(key=lambda x: (x["avg_pct"] if x["avg_pct"] is not None else -1), reverse=True)
    elif sort == "companies":
        items.sort(key=lambda x: x["companies"], reverse=True)
    else:
        items.sort(key=lambda x: x["total"], reverse=True)
    return items


@app.get("/api/stages")
def api_stages():
    rows = query_all(
        """
        SELECT
            stage,
            SUM(COALESCE(total_laid_off, 0)) AS total,
            COUNT(DISTINCT company COLLATE NOCASE) AS companies
        FROM layoffs_cleaned
        WHERE stage IS NOT NULL AND stage <> ''
        GROUP BY stage
        ORDER BY total DESC, companies DESC
        """,
        """
        SELECT
            stage,
            SUM(COALESCE(total_laid_off, 0)) AS total,
            COUNT(DISTINCT company) AS companies
        FROM layoffs_cleaned
        WHERE stage IS NOT NULL AND stage <> ''
        GROUP BY stage
        ORDER BY total DESC, companies DESC
        """,
    )
    return [{"stage": r["stage"], "total": int(r["total"] or 0), "companies": int(r["companies"] or 0)} for r in rows]


@app.get("/api/funding-vs-layoffs")
def api_funding_vs_layoffs():
    rows = company_summary_rows()
    pts = []
    for r in rows:
        funds = r["funds"]
        total = r["total"]
        if funds is not None and total is not None and float(funds) > 0 and float(total) > 0:
            pts.append({
                "company": r["company"],
                "funds": round(float(funds), 2),
                "total": int(total),
                "industry": r["industry"],
                "country": r["country"],
                "stage": r["stage"],
            })
    n = len(pts)
    if n > 1:
        xs = [math.log10(p["funds"]) for p in pts]
        ys = [math.log10(p["total"]) for p in pts]
        mx = sum(xs) / n
        my = sum(ys) / n
        cov = sum((x - mx) * (y - my) for x, y in zip(xs, ys))
        vx = sum((x - mx) ** 2 for x in xs)
        vy = sum((y - my) ** 2 for y in ys)
        slope = cov / vx if vx > 0 else 0.0
        intercept = my - slope * mx
        corr = cov / math.sqrt(vx * vy) if (vx > 0 and vy > 0) else 0.0
    else:
        slope = intercept = corr = 0.0
    return {"points": pts, "n": n, "r": round(corr, 4), "slope": round(slope, 5), "intercept": round(intercept, 5)}


@app.get("/api/companies")
def api_companies(
    q: str = Query(default=""),
    sort: str = Query(default="total"),
    limit: int = Query(default=60, ge=1, le=2000),
    offset: int = Query(default=0, ge=0),
):
    rows = company_summary_rows()
    total_companies = len(rows)
    ql = q.strip().lower()
    if ql:
        rows = [r for r in rows if ql in (r["company"] or "").lower()]
    if sort == "funds":
        rows.sort(key=lambda r: (r["funds"] is not None, float(r["funds"]) if r["funds"] is not None else -1, r["total"] is not None, int(r["total"]) if r["total"] is not None else -1), reverse=True)
    else:
        rows.sort(key=lambda r: (r["total"] is not None, int(r["total"]) if r["total"] is not None else -1, float(r["funds"]) if r["funds"] is not None else -1), reverse=True)
    total_matches = len(rows)
    page = rows[offset: offset + limit]
    return {
        "items": [
            {
                "company": r["company"],
                "total": int(r["total"]) if r["total"] is not None else None,
                "events": int(r["events"] or 1),
                "industry": r["industry"],
                "country": r["country"],
                "stage": r["stage"],
                "funds": round(float(r["funds"]), 2) if r["funds"] is not None else None,
            }
            for r in page
        ],
        "total_matches": total_matches,
        "total_companies": total_companies,
        "limit": limit,
        "offset": offset,
    }


@app.get("/api/validation")
def api_validation():
    raw_cnt = int(query_all("SELECT COUNT(*) AS cnt FROM layoffs_raw", "SELECT COUNT(*) AS cnt FROM layoffs_raw")[0]["cnt"])
    cln = query_all(
        """
        SELECT
            COUNT(*) AS cleaned_records,
            SUM(CASE WHEN total_laid_off IS NULL THEN 1 ELSE 0 END) AS null_total,
            SUM(CASE WHEN percentage_laid_off IS NULL THEN 1 ELSE 0 END) AS null_pct,
            SUM(CASE WHEN funds_raised_millions IS NULL THEN 1 ELSE 0 END) AS null_funds,
            SUM(CASE WHEN date IS NULL THEN 1 ELSE 0 END) AS null_date,
            SUM(CASE WHEN industry IS NULL THEN 1 ELSE 0 END) AS null_industry,
            SUM(CASE WHEN stage IS NULL THEN 1 ELSE 0 END) AS null_stage,
            SUM(CASE WHEN country IS NULL THEN 1 ELSE 0 END) AS null_country,
            SUM(CASE WHEN total_laid_off < 0 OR percentage_laid_off < 0 OR funds_raised_millions < 0 THEN 1 ELSE 0 END) AS negatives
        FROM layoffs_cleaned
        """,
        """
        SELECT
            COUNT(*) AS cleaned_records,
            SUM(CASE WHEN total_laid_off IS NULL THEN 1 ELSE 0 END) AS null_total,
            SUM(CASE WHEN percentage_laid_off IS NULL THEN 1 ELSE 0 END) AS null_pct,
            SUM(CASE WHEN funds_raised_millions IS NULL THEN 1 ELSE 0 END) AS null_funds,
            SUM(CASE WHEN `date` IS NULL THEN 1 ELSE 0 END) AS null_date,
            SUM(CASE WHEN industry IS NULL THEN 1 ELSE 0 END) AS null_industry,
            SUM(CASE WHEN stage IS NULL THEN 1 ELSE 0 END) AS null_stage,
            SUM(CASE WHEN country IS NULL THEN 1 ELSE 0 END) AS null_country,
            SUM(CASE WHEN total_laid_off < 0 OR percentage_laid_off < 0 OR funds_raised_millions < 0 THEN 1 ELSE 0 END) AS negatives
        FROM layoffs_cleaned
        """,
    )[0]
    dups_sql = """
        SELECT COUNT(*) AS dup_groups FROM (
            SELECT company, location, industry, total_laid_off, percentage_laid_off, {dcol}, stage, country, funds_raised_millions, COUNT(*) AS c
            FROM layoffs_cleaned
            GROUP BY company, location, industry, total_laid_off, percentage_laid_off, {dcol}, stage, country, funds_raised_millions
            HAVING c > 1
        ) t
    """
    dup_groups = int(query_all(dups_sql.format(dcol="date"), dups_sql.format(dcol="`date`"))[0]["dup_groups"])
    cleaned_cnt = int(cln["cleaned_records"] or 0)
    removed = raw_cnt - cleaned_cnt
    retained_pct = round((cleaned_cnt / raw_cnt) * 100.0, 2) if raw_cnt else 0.0
    return {
        "raw_records": raw_cnt,
        "cleaned_records": cleaned_cnt,
        "removed_records": removed,
        "retained_pct": retained_pct,
        "duplicate_groups": dup_groups,
        "negative_values": int(cln["negatives"] or 0),
        "nulls": {
            "total_laid_off": int(cln["null_total"] or 0),
            "percentage_laid_off": int(cln["null_pct"] or 0),
            "funds_raised_millions": int(cln["null_funds"] or 0),
            "date": int(cln["null_date"] or 0),
            "industry": int(cln["null_industry"] or 0),
            "stage": int(cln["null_stage"] or 0),
            "country": int(cln["null_country"] or 0),
        },
    }


@app.get("/api/analytics")
def api_analytics():
    cos = company_summary_rows()

    # Task 1: Layoff Concentration Analysis (deterministic tie-breaker, non-null layoffs)
    with_layoffs = sorted(
        [r for r in cos if r["total"] is not None and int(r["total"]) > 0],
        key=lambda r: (-int(r["total"]), (r["company"] or "").lower()),
    )
    overall_total = sum(int(r["total"]) for r in with_layoffs) or 1
    concentration = []
    for k in (5, 10, 20, 25, 50, 100):
        sub = sum(int(r["total"]) for r in with_layoffs[:k])
        concentration.append({"top_n": k, "layoffs": sub, "pct": round((sub / overall_total) * 100.0, 2)})
    concentration_companies = []
    running = 0
    for r in with_layoffs[:20]:
        t = int(r["total"])
        running += t
        concentration_companies.append({
            "company": r["company"],
            "total": t,
            "pct": round((t / overall_total) * 100.0, 2),
            "cumulative_layoffs": running,
            "cumulative_pct": round((running / overall_total) * 100.0, 2),
        })

    # Task 2: Layoff Severity Classification (contiguous half-open bounds on max_pct)
    sev_counts = {"Low": 0, "Moderate": 0, "High": 0, "Critical": 0}
    sev_total = 0
    for r in cos:
        mp = r.get("max_pct")
        if mp is None:
            continue
        mp = float(mp)
        sev_total += 1
        if mp < 0.25:
            sev_counts["Low"] += 1
        elif mp < 0.50:
            sev_counts["Moderate"] += 1
        elif mp < 1.00:
            sev_counts["High"] += 1
        else:
            sev_counts["Critical"] += 1
    severity = [
        {"category": cat, "companies": sev_counts[cat], "pct": round((sev_counts[cat] / sev_total) * 100.0, 2) if sev_total else 0.0}
        for cat in ("Low", "Moderate", "High", "Critical")
    ]

    # Task 3: Year-over-Year Growth and Decline (is_partial_year computed from max_date in api_yearly)
    yoy = api_yearly()

    # Task 4: Funding Tier x Severity Matrix (unrounded avg_pct, half-open bounds)
    tiers = ["Low", "Medium", "High", "Unknown"]
    sevs = ["Low", "Moderate", "High", "Critical", "Unknown"]
    matrix = {t: {s: 0 for s in sevs} for t in tiers}
    for r in cos:
        f = r["funds"]
        if f is None:
            ft = "Unknown"
        elif float(f) < 100:
            ft = "Low"
        elif float(f) < 1000:
            ft = "Medium"
        else:
            ft = "High"
        ap = r.get("avg_pct")
        if ap is None:
            st = "Unknown"
        elif float(ap) < 0.25:
            st = "Low"
        elif float(ap) < 0.50:
            st = "Moderate"
        elif float(ap) < 1.00:
            st = "High"
        else:
            st = "Critical"
        matrix[ft][st] += 1

    # Task 5: Industry Risk Analysis (company-equal-weighted, case-insensitive)
    ind_rows = query_all(
        """
        WITH co AS (
            SELECT LOWER(company) AS comp_key, industry,
                   SUM(total_laid_off) AS total_layoffs,
                   AVG(percentage_laid_off) AS avg_pct,
                   MAX(percentage_laid_off) AS max_pct
            FROM layoffs_cleaned
            WHERE company IS NOT NULL AND industry IS NOT NULL AND industry <> ''
            GROUP BY LOWER(company), industry
        )
        SELECT industry,
               COUNT(*) AS companies,
               SUM(total_layoffs) AS total_layoffs,
               ROUND(AVG(avg_pct) * 100, 1) AS avg_pct,
               SUM(CASE WHEN max_pct >= 1.0 THEN 1 ELSE 0 END) AS complete_layoffs
        FROM co
        GROUP BY industry
        """,
        """
        WITH co AS (
            SELECT company, industry,
                   SUM(total_laid_off) AS total_layoffs,
                   AVG(percentage_laid_off) AS avg_pct,
                   MAX(percentage_laid_off) AS max_pct
            FROM layoffs_cleaned
            WHERE company IS NOT NULL AND industry IS NOT NULL AND industry <> ''
            GROUP BY company, industry
        )
        SELECT industry,
               COUNT(*) AS companies,
               SUM(total_layoffs) AS total_layoffs,
               ROUND(AVG(avg_pct) * 100, 1) AS avg_pct,
               SUM(CASE WHEN max_pct >= 1.0 THEN 1 ELSE 0 END) AS complete_layoffs
        FROM co
        GROUP BY industry
        """,
    )
    industry_risk = []
    for ir in ind_rows:
        cc = int(ir["companies"] or 0)
        cl = int(ir["complete_layoffs"] or 0)
        industry_risk.append({
            "industry": ir["industry"],
            "companies": cc,
            "total_layoffs": int(ir["total_layoffs"]) if ir["total_layoffs"] is not None else None,
            "avg_pct": float(ir["avg_pct"]) if ir["avg_pct"] is not None else None,
            "complete_layoffs": cl,
            "complete_pct": round((cl / cc) * 100.0, 2) if cc else 0.0,
        })
    industry_risk.sort(key=lambda x: (x["complete_layoffs"], x["complete_pct"]), reverse=True)

    # Task 6: Statistical Outliers (> mean + 2 * STDDEV_POP, non-null layoffs)
    vals = [int(r["total"]) for r in with_layoffs]
    nv = len(vals)
    mean_v = (sum(vals) / nv) if nv else 0.0
    var_v = (sum((v - mean_v) ** 2 for v in vals) / nv) if nv else 0.0
    std_v = math.sqrt(var_v)
    threshold = mean_v + 2.0 * std_v
    outliers = [
        {
            "company": r["company"],
            "total": int(r["total"]),
            "industry": r["industry"],
            "country": r["country"],
            "deviation": round(int(r["total"]) - mean_v, 2),
            "z_score": round((int(r["total"]) - mean_v) / std_v, 2) if std_v > 0 else 0.0,
        }
        for r in with_layoffs if int(r["total"]) > threshold
    ]

    # Task 7: Company Survival / Failure Patterns
    surv_groups = {"Complete Workforce Layoff": [], "Retained Workforce": [], "Unknown": []}
    for r in cos:
        mp = r.get("max_pct")
        if mp is not None and float(mp) >= 1.0:
            g = "Complete Workforce Layoff"
        elif mp is not None:
            g = "Retained Workforce"
        else:
            g = "Unknown"
        surv_groups[g].append(r)
    total_co = len(cos) or 1
    survival = []
    for g in ("Complete Workforce Layoff", "Retained Workforce", "Unknown"):
        grp = surv_groups[g]
        fvals = [float(x["funds"]) for x in grp if x["funds"] is not None]
        lvals = [int(x["total"]) for x in grp if x["total"] is not None]
        survival.append({
            "status": g,
            "companies": len(grp),
            "pct": round((len(grp) / total_co) * 100.0, 2),
            "avg_funding": round(sum(fvals) / len(fvals), 2) if fvals else None,
            "avg_layoffs": round(sum(lvals) / len(lvals), 2) if lvals else None,
        })

    # Task 8: Multi-dimensional Company Ranking (complete-metric cohort only)
    def dense_rank_desc(items, key_fn):
        vals_sorted = sorted({key_fn(x) for x in items}, reverse=True)
        lookup = {v: i + 1 for i, v in enumerate(vals_sorted)}
        return [lookup[key_fn(x)] for x in items]

    cohort = [
        r for r in cos
        if r["funds"] is not None and r["total"] is not None and r.get("avg_pct") is not None
    ]
    lr = dense_rank_desc(cohort, lambda x: int(x["total"]))
    fr = dense_rank_desc(cohort, lambda x: float(x["funds"]))
    sr = dense_rank_desc(cohort, lambda x: round(float(x["avg_pct"]), 3))
    ranked_t8 = []
    for r, l_r, f_r, s_r in zip(cohort, lr, fr, sr):
        ranked_t8.append({
            "company": r["company"],
            "industry": r["industry"],
            "stage": r["stage"],
            "total_layoffs": int(r["total"]),
            "total_funding": round(float(r["funds"]), 2),
            "avg_layoff_percentage": round(float(r["avg_pct"]), 3),
            "layoff_rank": l_r,
            "funding_rank": f_r,
            "severity_rank": s_r,
            "combined_rank_score": l_r + f_r + s_r,
        })
    ranked_t8.sort(key=lambda x: (x["combined_rank_score"], (x["company"] or "").lower()))
    scores_sorted = sorted({x["combined_rank_score"] for x in ranked_t8})
    score_lookup = {s: i + 1 for i, s in enumerate(scores_sorted)}
    for item in ranked_t8:
        item["overall_rank"] = score_lookup[item["combined_rank_score"]]

    return {
        "concentration": concentration,
        "concentration_companies": concentration_companies,
        "overall_total": overall_total,
        "severity": severity,
        "yoy": yoy,
        "funding_severity_matrix": {"tiers": tiers, "severities": sevs, "counts": matrix},
        "industry_risk": industry_risk[:8],
        "outliers": {
            "mean": round(mean_v, 2),
            "std_dev": round(std_v, 2),
            "threshold": round(threshold, 2),
            "count": len(outliers),
            "items": outliers[:10],
        },
        "survival": survival,
        "multi_dim_ranking": {"cohort_size": len(ranked_t8), "items": ranked_t8[:15]},
    }


@app.get("/api/distribution")
def api_distribution():
    """Company-level statistical distribution of total layoffs (valid positive totals only, case-insensitive deduplicated)."""
    cos = company_summary_rows()
    vals = sorted(int(r["total"]) for r in cos if r["total"] is not None and int(r["total"]) > 0)
    excluded = len(cos) - len(vals)
    n = len(vals)
    if n == 0:
        return {"n": 0, "excluded": excluded, "bins": [], "stats": {}}

    def percentile(sorted_arr, p):
        if len(sorted_arr) == 1:
            return float(sorted_arr[0])
        idx = (len(sorted_arr) - 1) * p
        lo = int(math.floor(idx))
        hi = int(math.ceil(idx))
        if lo == hi:
            return float(sorted_arr[lo])
        return sorted_arr[lo] + (sorted_arr[hi] - sorted_arr[lo]) * (idx - lo)

    mean_v = sum(vals) / n
    var_v = sum((v - mean_v) ** 2 for v in vals) / n
    std_v = math.sqrt(var_v)
    skew = (sum(((v - mean_v) / std_v) ** 3 for v in vals) / n) if std_v > 0 else 0.0
    q1 = percentile(vals, 0.25)
    median_v = percentile(vals, 0.50)
    q3 = percentile(vals, 0.75)

    bin_defs = [
        ("1–25", 1, 25),
        ("26–50", 26, 50),
        ("51–100", 51, 100),
        ("101–250", 101, 250),
        ("251–500", 251, 500),
        ("501–1,000", 501, 1000),
        ("1,001–2,500", 1001, 2500),
        ("2,501–5,000", 2501, 5000),
        ("5,001+", 5001, None),
    ]
    bins = []
    for label, lo, hi in bin_defs:
        cnt = sum(1 for v in vals if v >= lo and (hi is None or v <= hi))
        bins.append({
            "label": label,
            "min": lo,
            "max": hi,
            "count": cnt,
            "pct": round((cnt / n) * 100.0, 2),
        })

    if skew > 0.5:
        direction = "right-skewed"
    elif skew < -0.5:
        direction = "left-skewed"
    else:
        direction = "roughly symmetric"

    return {
        "n": n,
        "excluded": excluded,
        "stats": {
            "min": vals[0],
            "q1": round(q1, 1),
            "median": round(median_v, 1),
            "q3": round(q3, 1),
            "iqr": round(q3 - q1, 1),
            "mean": round(mean_v, 1),
            "max": vals[-1],
            "std_dev": round(std_v, 1),
            "skewness": round(skew, 2),
            "direction": direction,
        },
        "bins": bins,
    }


@app.get("/")
def serve_index():
    return FileResponse(FRONTEND_DIR / "index.html")
