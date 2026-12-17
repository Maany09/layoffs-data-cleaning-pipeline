USE `world_layoffs`;

SELECT *
FROM layoffs_staging2;

-- Top 10 companies by total layoffs

SELECT company,
SUM(total_laid_off) total_layoffs
FROM layoffs_staging2
WHERE total_laid_off IS NOT NULL
GROUP BY company
ORDER BY total_layoffs DESC
LIMIT 10;


-- Companies affected each year

SELECT *
FROM layoffs_staging2;

SELECT YEAR(`date`) `year`,
COUNT(DISTINCT(company)) as companies_affected
FROM layoffs_staging2
WHERE total_laid_off > 0
AND company IS NOT NULL
AND `date` IS NOT NULL
GROUP BY `year`
ORDER BY `year` ASC;

-- Company-wise yearly layoffs

SELECT *
FROM layoffs_staging2;

SELECT company,
YEAR(`date`) as `year`,
SUM(total_laid_off) as employee_layoff
FROM layoffs_staging2
WHERE company IS NOT NULL
AND `date` IS NOT NULL
AND total_laid_off IS NOT NULL
GROUP BY company, `year`
ORDER BY company, `year` ASC;


-- Highest single-record layoff by company


SELECT *
FROM layoffs_staging2;

SELECT company,
MAX(total_laid_off) as max_layoff
FROM layoffs_staging2
WHERE total_laid_off IS NOT NULL
AND company IS NOT NULL
GROUP BY company
ORDER BY max_layoff DESC;

SELECT company,
MAX(total_laid_off) as max_layoff
FROM layoffs_staging2
WHERE total_laid_off IS NOT NULL
AND company IS NOT NULL
GROUP BY company
ORDER BY max_layoff DESC
LIMIT 10;


-- Rank companies by total layoffs


SELECT company,
SUM(total_laid_off) total_layoff,
DENSE_RANK() OVER(ORDER BY SUM(total_laid_off) desc) `rank`
FROM layoffs_staging2
WHERE total_laid_off IS NOT NULL
AND total_laid_off IS NOT NULL
GROUP BY company
ORDER BY total_layoff DESC;


-- Companies with 100% layoff

SELECT *
FROM layoffs_staging2;

SELECT company
industry,
country,
`date`,
percentage_laid_off
FROM layoffs_staging2
WHERE percentage_laid_off = 1
ORDER BY `date` ASC;


-- Company layoff frequency

SELECT *
FROM layoffs_staging2;

SELECT company,
total_laid_off
FROM layoffs_staging2
WHERE total_laid_off > 0
AND company IS NOT NULL
ORDER BY total_laid_off DESC
LIMIT 10;