# MySQL Data Cleaning — Global Tech Layoffs (2020–2023)

![MySQL](https://img.shields.io/badge/MySQL-4479A1?style=for-the-badge&logo=mysql&logoColor=white)
![SQL](https://img.shields.io/badge/SQL-CC2927?style=for-the-badge&logo=databricks&logoColor=white)
![Git](https://img.shields.io/badge/Git-F05032?style=for-the-badge&logo=git&logoColor=white)
![GitHub](https://img.shields.io/badge/GitHub-181717?style=for-the-badge&logo=github&logoColor=white)


An end-to-end data cleaning project built using **MySQL**, transforming a raw global technology layoffs dataset into a structured and validated dataset. The project follows a systematic SQL workflow covering data exploration, duplicate removal, standardization, missing-value treatment, and data validation.

---

## Project Workflow

| **#** | **Phase** | **Description** |
| ----- | --------- | --------------- |
| 1 | [Data Exploration](#1-data-exploration) | Understanding the dataset structure, distributions, and data-quality issues |
| 2 | [Data Cleaning](#2-data-cleaning) | Removing duplicates, standardizing values, correcting inconsistencies, and handling NULL values |
| 3 | [Data Validation](#3-data-validation) | Verifying record counts, duplicates, NULL values, whitespace, dates, and numerical consistency |
| 4 | [Cleaned Dataset Export](#4-cleaned-dataset-export) | Exporting and verifying the final cleaned dataset in CSV format |

The entire workflow was performed on the `world_layoffs` MySQL database, using staging tables to perform transformations while preserving the original dataset.

---

## Repository Structure

```text
layoffs-data-cleaning-pipeline/
│
├── datasets/
│   ├── layoffs_raw.csv
│   └── layoffs_cleaned.csv
│
├── sql scripts/
│   ├── 01_data_exploration.sql
│   ├── 02_data_cleaning.sql
│   └── 03_data_validation.sql
│
├── eda/
│   ├── 01_overview_metrics.sql
│   ├── 02_time_series_analysis.sql
│   ├── 03_industry_analysis.sql
│   ├── 04_country_analysis.sql
│   ├── 05_company_analysis.sql
│   ├── 06_stage_analysis.sql
│   └── 07_funding_analysis.sql
│
├── advanced analytics/
│   └── advanced_buisness_analytics.sql
│
├── sql/
│   ├── schema_and_views.sql
│   └── seed_from_csv.py
│
├── backend/
│   ├── main.py
│   └── requirements.txt
│
├── frontend/
│   └── index.html
│
├── .env.example
├── .gitignore
└── README.md
```

---

## 1. Data Exploration

The first phase focused on understanding the raw dataset, examining its structure, and identifying data-quality issues before performing any transformations.

**Exploration performed:**

| **Analysis** | **SQL Operations** |
| ------------ | ------------------ |
| Dataset inspection | `SELECT`, `DESCRIBE` |
| Record count | `COUNT()` |
| Missing-value analysis | `IS NULL` |
| Categorical analysis | `DISTINCT`, `GROUP BY` |
| Industry and country distributions | `GROUP BY`, `ORDER BY` |
| Company-wise layoffs | Aggregation and sorting |
| Numerical analysis | `MIN()`, `MAX()`, `AVG()`, `SUM()` |
| Date range inspection | `MIN()`, `MAX()` |
| Empty-value inspection | Conditional filtering |

**Key observations:**

- Identified missing values across multiple columns.
- Examined inconsistent industry and country classifications.
- Investigated duplicate records and empty strings.
- Analyzed layoff distributions across companies, industries, and countries.
- Reviewed numerical values and date ranges to understand the dataset.

→ [Data Exploration SQL Script](sql/01_data_exploration.sql)

---

## 2. Data Cleaning

This phase involved transforming the raw data into a consistent structure using MySQL. All cleaning operations were performed on staging tables, keeping the original table unchanged.

### A. Duplicate Detection and Removal

- Created staging tables to preserve the original dataset.
- Used Common Table Expressions (CTEs) to structure duplicate-detection queries.
- Applied `ROW_NUMBER()` with `PARTITION BY` to identify duplicate records.
- Used row numbering to isolate duplicate entries and retain one record from each duplicate group.

**SQL concepts:** `CTE`, `ROW_NUMBER()`, `PARTITION BY`, `DELETE`.

### B. Text Cleaning and Standardization

- Applied `TRIM()` to remove leading and trailing whitespace.
- Standardized inconsistent industry classifications.
- Corrected country naming inconsistencies.
- Reviewed company and location values for consistency.
- Standardized industry terminology, including `Crypto` to `Crypto Currency`.

**SQL concepts:** `TRIM()`, `UPDATE`, `WHERE`, `LIKE`.

### C. Missing-Value Treatment

- Profiled NULL values across all nine columns.
- Investigated missing industry values using company information.
- Populated missing industry classifications where identification was possible.
- Addressed missing date and funding-stage values.
- Removed records where both `total_laid_off` and `percentage_laid_off` were NULL.
- Preserved records where only one layoff metric was missing.
- Retained unavailable funding information as NULL instead of replacing it with zero.

**SQL concepts:** `IS NULL`, `UPDATE`, `DELETE`, conditional filtering.

### D. Character Encoding Correction

Identified and corrected improperly encoded location names.

**Example:**

```text
DÃ¼sseldorf → Dusseldorf
```

### E. Date and Numerical Data Handling

- Standardized date values.
- Reviewed numeric columns and their data types.
- Examined missing numerical values.
- Preserved decimal precision in percentage and funding values.
- Distinguished missing values from actual zero values.

→ [Data Cleaning SQL Script](sql/02_data_cleaning.sql)

---

## 3. Data Validation

After completing the cleaning operations, a separate validation phase was performed to evaluate the consistency and quality of the resulting dataset.

| **Validation** | **What was checked** |
| -------------- | -------------------- |
| Record count | Compared original and final dataset sizes |
| Duplicate validation | Grouped records using all nine original columns |
| NULL validation | Counted missing values across every column |
| Empty string validation | Checked text columns for empty values |
| Whitespace validation | Used `TRIM()` to identify whitespace inconsistencies |
| Standardization validation | Reviewed distinct values and their frequencies |
| Date validation | Examined minimum, maximum, and out-of-range dates |
| Numerical validation | Checked negative values and percentages exceeding 100 |
| Data type validation | Reviewed column definitions and numerical statistics |

**Validation results:**

- Final record count verified at 1,995.
- All 15 empty-string and whitespace validation checks returned zero problematic values.
- NULL values were reviewed against the cleaning decisions.
- Duplicate combinations were checked using all nine original dataset columns.
- Date and numerical validation queries were executed.

→ [Data Validation SQL Script](sql/03_data_validation.sql)

---

## 4. Cleaned Dataset Export

The final cleaned dataset was exported from MySQL Workbench into CSV format.

**Export details:**

| **Property** | **Result** |
| ------------ | ---------- |
| Source table | `layoffs_staging2` |
| Export format | CSV |
| Records exported | 1,995 |
| Columns exported | 9 |
| Helper columns | Excluded |
| NULL representation | `NULL` |

The exported dataset was independently checked in **Visual Studio Code and Microsoft Excel** to verify the records, column structure, and representation of missing values.

→ [Download Cleaned Dataset](dataset/layoffs_cleaned.csv)

---

## Project Results

| **Metric** | **Result** |
| ---------- | --------: |
| Original Records | 2,361 |
| Final Cleaned Records | 1,995 |
| Records Removed | 366 |
| Records Retained | 84.50% |
| Original Dataset Columns | 9 |
| Empty String / Whitespace Checks | 15 |
| Remaining NULL — `total_laid_off` | 378 |
| Remaining NULL — `percentage_laid_off` | 423 |
| Remaining NULL — `funds_raised_millions` | 165 |

---

## Tech Stack

- **MySQL** — Database engine and SQL-based data transformations.
- **MySQL Workbench** — Query development, execution, database inspection, and CSV export.
- **SQL** — CTEs, window functions, aggregate functions, conditional logic, and data manipulation.
- **Visual Studio Code** — SQL script organization and CSV inspection.
- **Git & GitHub** — Version control and project documentation.

---

## SQL Concepts Demonstrated

- Data exploration and profiling
- Common Table Expressions (CTEs)
- Window functions and `ROW_NUMBER()`
- Duplicate detection and removal
- Data standardization and text cleaning
- NULL identification and treatment
- Conditional updates and deletions
- Aggregate functions and grouping
- Date and numerical validation
- CSV data export

---

## Live Web Application (FastAPI + MySQL)

This repository includes an interactive, scroll-driven editorial web application powered directly by the cleaned SQL dataset.

### Quick start (SQLite mirror)

```bash
pip install -r backend/requirements.txt
python sql/seed_from_csv.py
uvicorn backend.main:app --reload --port 8000
```

Open `http://127.0.0.1:8000`.

### Connect to MySQL 8

1. Copy `.env.example` to `.env` and fill in your `MYSQL_USER`, `MYSQL_PASSWORD`, and `MYSQL_DATABASE`.
2. Install the MySQL driver: `pip install pymysql`
3. Load schema, views, and cleaned rows: `python sql/seed_from_csv.py --mysql`
4. Set `DB_MODE=mysql` in `.env` and restart `uvicorn backend.main:app --reload --port 8000`.

### API Endpoints

- `GET /api/health`
- `GET /api/meta`
- `GET /api/cleaning-demo`
- `GET /api/countries`
- `GET /api/timeline/monthly`
- `GET /api/timeline/yearly`
- `GET /api/industries?sort=total|pct|companies`
- `GET /api/stages`
- `GET /api/funding-vs-layoffs`
- `GET /api/companies?q=&sort=total|funds&limit=60&offset=0`
- `GET /api/validation`
- `GET /api/analytics`
- `GET /api/distribution`

---

## Author

**Maany Kansara**  
Computer Engineering Student  
[GitHub Profile](https://github.com/Maany09)

---

