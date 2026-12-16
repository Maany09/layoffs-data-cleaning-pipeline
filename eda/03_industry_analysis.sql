SELECT *
FROM layoffs_staging2;

-- Total layoffs by industry

SELECT industry,
SUM(total_laid_off) total_layoffs
FROM layoffs_staging2
GROUP BY industry
HAVING total_layoffs IS NOT NULL
ORDER BY total_layoffs DESC;


-- Highest Layoff by industry

SELECT industry,
SUM(total_laid_off) total_layoffs
FROM layoffs_staging2
GROUP BY industry
HAVING total_layoffs IS NOT NULL
ORDER BY total_layoffs DESC
LIMIT 1;


-- Lowest Layoff by industry

SELECT industry,
SUM(total_laid_off) total_layoffs
FROM layoffs_staging2
GROUP BY industry
HAVING total_layoffs IS NOT NULL
ORDER BY total_layoffs ASC
LIMIT 1;


-- Company count by industry

SELECT DISTINCT(industry),
COUNT(DISTINCT(company)) AS companies_affected
FROM layoffs_staging2
WHERE total_laid_off > 0
AND industry IS NOT NULL
GROUP BY industry
ORDER BY companies_affected DESC;


-- Average layoffs by industry

SELECT *
FROM layoffs_staging2;

SELECT DISTINCT(industry) AS industry,
AVG(total_laid_off) avg_layoff
FROM layoffs_staging2
GROUP BY industry
HAVING industry IS NOT NULL 
AND avg_layoff IS NOT NULL
ORDER BY avg_layoff DESC;


-- Industry-wise yearly layoffs

SELECT *
FROM layoffs_staging2;


SELECT industry,
YEAR(`date`) as `year`,
SUM(total_laid_off) as total_layoff
FROM layoffs_staging2
WHERE total_laid_off IS NOT NULL
GROUP BY YEAR(`date`), industry
ORDER BY industry, `year`;


-- Highest single-record layoffs by industry


SELECT DISTINCT(industry),
MAX(total_laid_off) as highest_single_record_layoff
FROM layoffs_staging2
GROUP BY industry
HAVING highest_single_record_layoff IS NOT NULL
ORDER BY highest_single_record_layoff DESC;


-- Industry-wise layoff percentage

SELECT *
FROM layoffs_staging2;

SELECT DISTINCT(industry),
ROUND(AVG(percentage_laid_off), 5) as avg_layoff_percentage
FROM layoffs_staging2
WHERE percentage_laid_off IS NOT NULL
GROUP BY industry
ORDER BY avg_layoff_percentage DESC;


-- Industry ranking by total layoffs

SELECT *
FROM layoffs_staging2;


SELECT DISTINCT(industry),
SUM(total_laid_off) as total_layoff,
DENSE_RANK() OVER(ORDER BY SUM(total_laid_off) DESC) AS industry_rank
FROM layoffs_staging2
WHERE industry IS NOT NULL
AND total_laid_off IS NOT NULL
GROUP BY industry;


