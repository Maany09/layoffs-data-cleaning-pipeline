USE world_layoffs;

SELECT * 
FROM layoffs;

SELECT COUNT(*)
FROM layoffs; 

DESCRIBE layoffs;

-- Check null values

SELECT SUM(company IS NULL) as null_company,
SUM(location IS NULL) as null_loc,
SUM(industry IS NULL) as null_industry,
SUM(total_laid_off IS NULL) as null_total_laidoff,
SUM(percentage_laid_off IS NULL) as null_percentage_laidoff,
SUM(`date` IS NULL) as null_date,
SUM(stage IS NULL) AS null_stage,
SUM(country IS NULL) AS null_country,
SUM(funds_raised_millions IS NULL) AS null_funds
FROM layoffs;


-- Check distincts

SELECT *
FROM layoffs;


SELECT DISTINCT location
FROM layoffs
ORDER BY location;

SELECT DISTINCT industry
FROM layoffs;

SELECT DISTINCT stage
FROM layoffs;

SELECT DISTINCT country
FROM layoffs
ORDER BY country;

-- DATA DISTRIBUTION

-- Total layoffs by country
SELECT country, SUM(total_laid_off) AS total_layoffs
FROM layoffs
GROUP BY country
ORDER BY total_layoffs DESC;

-- Total layoffs by industry
SELECT industry, SUM(total_laid_off) AS total_layoffs
FROM layoffs
GROUP BY industry
ORDER BY total_layoffs DESC;

-- Total layoffs by company
SELECT company, SUM(total_laid_off) AS total_layoffs
FROM layoffs
GROUP BY company
ORDER BY total_layoffs DESC
LIMIT 50;

-- DUPLICATE RECORDS

WITH cte_check_duplicate_records AS
(
SELECT *,
	ROW_NUMBER() OVER(PARTITION BY company, location, industry,
	total_laid_off,
	percentage_laid_off, date, stage,
	country, funds_raised_millions) AS row_num
	FROM layoffs
)
SELECT *
FROM cte_check_duplicate_records
WHERE row_num > 1;

-- DATA INCONSISTENCIES

SELECT *
FROM layoffs_staging2
WHERE company = ''
OR location = ''
OR industry = '' OR industry IS NULL OR industry = 'Travel'
OR total_laid_off = '' OR total_laid_off IS NULL
OR percentage_laid_off = ''
OR country = ''
OR funds_raised_millions IS NULL OR funds_raised_millions = '';


-- Numerical Inspection

SELECT * FROM layoffs;

SELECT 
MIN(total_laid_off) AS min_layoffs,
MAX(total_laid_off) as max_layoffs,
AVG(total_laid_off) as avg_layoffs
FROM layoffs;

SELECT 
MIN(funds_raised_millions) AS min_funds,
MAX(funds_raised_millions) as max_funds,
AVG(funds_raised_millions) as avg_funds
FROM layoffs;
