SELECT *
FROM layoffs_staging2;

-- total layoffs by country

SELECT DISTINCT(country),
SUM(total_laid_off) as total_layoffs
FROM layoffs_staging2
WHERE country IS NOT NULL
AND total_laid_off IS NOT NULL
GROUP BY country
ORDER BY total_layoffs DESC;


-- Companies affected by country

SELECT *
FROM layoffs_staging2;


SELECT country,
COUNT(DISTINCT(company)) AS companies_affected
FROM layoffs_staging2
WHERE total_laid_off > 0
AND country IS NOT NULL
GROUP BY country
ORDER BY companies_affected DESC;


-- Avg layoff for each country

SELECT *
FROM layoffs_staging2;


SELECT DISTINCT(country),
ROUND(AVG(total_laid_off),2) as avg_layoff
FROM layoffs_staging2
GROUP BY country
ORDER BY avg_layoff DESC;


-- Yearly layoffs by country

SELECT *
FROM layoffs_staging2;

SELECT DISTINCT(country),
YEAR(`date`) `year`,
SUM(total_laid_off) as total_layoff
FROM layoffs_staging2
GROUP BY country,YEAR(`date`)
HAVING SUM(total_laid_off) IS NOT NULL
ORDER BY country, 
`year` ASC;


-- Highest single-record layoffs by country

SELECT *
FROM layoffs_staging2;


SELECT country,
MAX(total_laid_off) as max_layoffs
FROM layoffs_staging2
WHERE total_laid_off IS NOT NULL
GROUP BY country
ORDER BY max_layoffs DESC
LIMIT 10;



-- Ranking countries by total layoffs

SELECT *
FROM layoffs_staging2;

SELECT country,
SUM(total_laid_off) as total_layoff,
DENSE_RANK() OVER(ORDER BY SUM(total_laid_off) DESC) as `rank`
FROM layoffs_staging2
WHERE total_laid_off IS NOT NULL
GROUP BY country;
