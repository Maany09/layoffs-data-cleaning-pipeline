-- DATA VALIDATION

SELECT *
FROM layoffs_staging2;

SELECT count(*)
FROM layoffs_staging2;


WITH validate_duplicates AS
(
	SELECT company, location, industry, total_laid_off,
	percentage_laid_off, `date`, stage, country,
	funds_raised_millions,
	COUNT(*) AS copies
	FROM layoffs_staging2
	GROUP BY company, location, industry, total_laid_off,
	percentage_laid_off, `date`, stage, country,
	funds_raised_millions
    HAVING copies > 1
	)
SELECT *
FROM validate_duplicates
WHERE copies > 1;


WITH validate_duplicates AS
(
    SELECT
        company, location, industry, total_laid_off,
        percentage_laid_off, `date`, stage, country,
        funds_raised_millions,
        COUNT(*) AS copies
    FROM layoffs_staging2
    GROUP BY
        company, location, industry, total_laid_off,
        percentage_laid_off, `date`, stage, country,
        funds_raised_millions
)
SELECT
    CASE
        WHEN COUNT(CASE WHEN copies > 1 THEN 1 END) = 0
        THEN 'No duplicates found'
        ELSE 'Duplicates found'
    END AS validation_status
FROM validate_duplicates;



SELECT 
SUM(company IS NULL) as null_company,
SUM(location IS NULL) as null_loc,
SUM(industry IS NULL) as null_industry,
SUM(total_laid_off IS NULL) as null_total_laidoff,
SUM(percentage_laid_off IS NULL) as null_percentage_laidoff,
SUM(`date` IS NULL) as null_date,
SUM(stage IS NULL) AS null_stage,
SUM(country IS NULL) AS null_country,
SUM(funds_raised_millions IS NULL) AS null_funds
FROM layoffs_staging2;

SELECT *
FROM layoffs_staging2;

SELECT
    SUM(company = '') AS company_empty,
    SUM(TRIM(company) = '') AS company_whitespace_only,
    SUM(company <> TRIM(company)) AS company_extra_spaces,

    SUM(location = '') AS location_empty,
    SUM(TRIM(location) = '') AS location_whitespace_only,
    SUM(location <> TRIM(location)) AS location_extra_spaces,

    SUM(industry = '') AS industry_empty,
    SUM(TRIM(industry) = '') AS industry_whitespace_only,
    SUM(industry <> TRIM(industry)) AS industry_extra_spaces,

    SUM(stage = '') AS stage_empty,
    SUM(TRIM(stage) = '') AS stage_whitespace_only,
    SUM(stage <> TRIM(stage)) AS stage_extra_spaces,

    SUM(country = '') AS country_empty,
    SUM(TRIM(country) = '') AS country_whitespace_only,
    SUM(country <> TRIM(country)) AS country_extra_spaces

FROM layoffs_staging2;


-- For industry
SELECT DISTINCT industry
FROM layoffs_staging2
ORDER BY industry;

SELECT industry, COUNT(*) AS total_records
FROM layoffs_staging2
GROUP BY industry
ORDER BY total_records DESC;


-- For countries
SELECT DISTINCT country
FROM layoffs_staging2
ORDER BY country;

SELECT DISTINCT country, COUNT(*) as total_records
FROM layoffs_staging2
GROUP BY country
ORDER BY total_records;


-- For Location

SELECT DISTINCT location
FROM layoffs_staging2
ORDER BY location;

SELECT DISTINCT location, COUNT(*) as total_records
FROM layoffs_staging2
GROUP BY location
ORDER BY total_records;


SELECT MIN(`date`) as earliest_date,
MAX(`date`) as latest_date
FROM layoffs_staging2;

SELECT *
FROM layoffs_staging2
WHERE `date` < '2023-03-06' OR `date` > '2020-03-11'
ORDER BY `date`;

SELECT *
FROM layoffs_staging2
WHERE total_laid_off < 0
   OR percentage_laid_off < 0
   OR funds_raised_millions < 0;
   
SELECT *
FROM layoffs_staging2
WHERE percentage_laid_off > 100;

SELECT
    MIN(total_laid_off) AS min_layoffs,
    MAX(total_laid_off) AS max_layoffs,
    AVG(total_laid_off) AS avg_layoffs,
    SUM(total_laid_off) AS total_layoffs,

    MIN(percentage_laid_off) AS min_percentage,
    MAX(percentage_laid_off) AS max_percentage,
    AVG(percentage_laid_off) AS avg_percentage,

    MIN(funds_raised_millions) AS min_funds,
    MAX(funds_raised_millions) AS max_funds,
    AVG(funds_raised_millions) AS avg_funds
FROM layoffs_staging2;

DESCRIBE layoffs_staging2;

SELECT *
FROM layoffs_staging2;