USE world_layoffs;

SELECT *
FROM layoffs_staging2;	

-- Total Laid off

SELECT SUM(total_laid_off)
FROM layoffs_staging2; -- 383659

SELECT company,
COUNT(*) as total_layoffs,
SUM(total_laid_off) as total_employees_laidoff
FROM layoffs_staging2
GROUP BY company
ORDER BY company;


-- DATE RANGE

SELECT MIN(`date`) AS earliest_date,
MAX(`date`) AS latest_date
FROM layoffs_staging2;


SELECT DISTINCT(company)
FROM layoffs_staging2;

SELECT COUNT(DISTINCT(company)) AS no_of_companies
FROM layoffs_staging2;

SELECT COUNT(DISTINCT (country)) AS no_of_country
FROM layoffs_staging2;

SELECT DISTINCT(country)
FROM layoffs_staging2;

SELECT COUNT(DISTINCT(industry)) AS no_of_industry
FROM layoffs_staging2;

SELECT DISTINCT(industry)
FROM layoffs_staging2;


-- Avg layoffs

SELECT AVG(total_laid_off) AS average_layoffs
FROM layoffs_staging2;

SELECT company,AVG(total_laid_off) AS average_layoffs
FROM layoffs_staging2
GROUP BY company
ORDER BY company;

-- MAX LAYOFF IN ONE RECORD

SELECT MAX(total_laid_off)
FROM layoffs_staging2;

SELECT company,SUM(total_laid_off) AS total_layoff_of_company
FROM layoffs_staging2
GROUP BY company
ORDER BY SUM(total_laid_off) DESC
LIMIT 1;

SELECT company,SUM(total_laid_off) as total_layoff_of_company
FROM layoffs_staging2
GROUP BY company
HAVING SUM(total_laid_off) IS NOT NULL
ORDER BY SUM(total_laid_off)
LIMIT 1;


-- TOTAL FUNDS RAISED

SELECT SUM(funds_raised_millions) as total_funds_raised
FROM layoffs_staging2;

SELECT company,MAX(funds_raised_millions) as max_funds_raised_by_company
FROM layoffs_staging2
GROUP BY company
ORDER BY MAX(funds_raised_millions) DESC
LIMIT 1;

SELECT company,MIN(funds_raised_millions) min_funds_raisedby_company
FROM layoffs_staging2
GROUP BY company
HAVING MIN(funds_raised_millions) IS NOT NULL
ORDER BY MIN(funds_raised_millions) ASC
LIMIT 1;

