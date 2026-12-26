-- MySQL 8 Schema & Analytical Views for Global Tech Layoffs (2020-2023)
-- Clean, typed, null-safe, and ONLY_FULL_GROUP_BY compliant.

CREATE DATABASE IF NOT EXISTS world_layoffs
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

USE world_layoffs;

CREATE TABLE IF NOT EXISTS layoffs_raw (
  id INT AUTO_INCREMENT PRIMARY KEY,
  company VARCHAR(255) NULL,
  location VARCHAR(255) NULL,
  industry VARCHAR(120) NULL,
  total_laid_off INT NULL,
  percentage_laid_off DECIMAL(6,4) NULL,
  date_raw VARCHAR(40) NULL,
  stage VARCHAR(100) NULL,
  country VARCHAR(120) NULL,
  funds_raised_millions DECIMAL(12,2) NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS layoffs_cleaned (
  id INT AUTO_INCREMENT PRIMARY KEY,
  company VARCHAR(255) NOT NULL,
  location VARCHAR(255) NULL,
  industry VARCHAR(120) NULL,
  total_laid_off INT NULL,
  percentage_laid_off DECIMAL(6,4) NULL,
  date DATE NULL,
  stage VARCHAR(100) NULL,
  country VARCHAR(120) NULL,
  funds_raised_millions DECIMAL(12,2) NULL,
  INDEX idx_date (`date`),
  INDEX idx_country (country),
  INDEX idx_industry (industry),
  INDEX idx_stage (stage),
  INDEX idx_company (company)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS country_lookup (
  country VARCHAR(120) PRIMARY KEY,
  atlas VARCHAR(160) NOT NULL,
  lat DOUBLE NOT NULL,
  lon DOUBLE NOT NULL
) ENGINE=InnoDB;

-- Monthly totals with cumulative rolling sum
CREATE OR REPLACE VIEW vw_monthly_layoffs AS
WITH m AS (
  SELECT
    DATE_FORMAT(`date`, '%Y-%m') AS label,
    SUM(COALESCE(total_laid_off, 0)) AS total
  FROM layoffs_cleaned
  WHERE `date` IS NOT NULL
  GROUP BY DATE_FORMAT(`date`, '%Y-%m')
)
SELECT
  label,
  total,
  SUM(total) OVER (ORDER BY label) AS rolling_total
FROM m
ORDER BY label;

-- One row per company with primary country/industry/stage weighted by highest layoffs
CREATE OR REPLACE VIEW vw_company_summary AS
WITH ranked_country AS (
  SELECT
    company,
    country,
    ROW_NUMBER() OVER (
      PARTITION BY company
      ORDER BY SUM(COALESCE(total_laid_off, 0)) DESC, COUNT(*) DESC, country ASC
    ) AS rn
  FROM layoffs_cleaned
  WHERE country IS NOT NULL AND country <> ''
  GROUP BY company, country
),
ranked_meta AS (
  SELECT
    company,
    industry,
    stage,
    ROW_NUMBER() OVER (
      PARTITION BY company
      ORDER BY SUM(COALESCE(total_laid_off, 0)) DESC, COUNT(*) DESC
    ) AS rn
  FROM layoffs_cleaned
  GROUP BY company, industry, stage
),
agg AS (
  SELECT
    company,
    SUM(total_laid_off) AS total,
    COUNT(*) AS events,
    MAX(funds_raised_millions) AS funds,
    AVG(percentage_laid_off) AS avg_pct,
    MAX(percentage_laid_off) AS max_pct
  FROM layoffs_cleaned
  GROUP BY company
)
SELECT
  a.company,
  a.total,
  a.events,
  rm.industry,
  rc.country,
  rm.stage,
  a.funds,
  a.avg_pct,
  a.max_pct
FROM agg a
LEFT JOIN ranked_country rc ON rc.company = a.company AND rc.rn = 1
LEFT JOIN ranked_meta rm ON rm.company = a.company AND rm.rn = 1;
