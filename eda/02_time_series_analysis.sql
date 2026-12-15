USE world_layoffs;


SELECT *
FROM layoffs_staging2;

SELECT DISTINCT(YEAR(`date`)) AS `year`,
SUM(total_laid_off) AS total_layoff
FROM layoffs_staging2
GROUP BY `year`
ORDER BY total_layoff DESC; -- 2022 HAS HIGHEST LAYOFF 160661

SELECT MONTHNAME(`date`) AS `month`,
SUM(total_laid_off) as total_layoff_month
FROM layoffs_staging2
GROUP BY `month`
ORDER BY total_layoff_month DESC
LIMIT 1;  -- JANUARY HAS MOST LAYOFF 92537


-- YEAR BY YEAR COMPARISON

WITH total_layoff_year as 
	(
	SELECT YEAR (`date`) as year_param, 
	SUM(total_laid_off) as total_layoff
	FROM layoffs_staging2
	GROUP BY year_param
    ORDER BY year_param 
	), 
previous_year_layoff as
	(
	SELECT year_param, total_layoff,
	LAG(total_layoff) OVER(ORDER BY year_param) as previous_year_layoff
	FROM total_layoff_year
	)
SELECT year_param, total_layoff, previous_year_layoff,
total_layoff-previous_year_layoff AS difference
FROM previous_year_layoff;


-- Rolling total of layoffs

SELECT *
FROM layoffs_staging2;

WITH monthly_total_layoff AS (
    SELECT
        DATE_FORMAT(`date`, '%b %Y') AS `month`,
        DATE_FORMAT(`date`, '%Y-%m') AS month_order,
        SUM(total_laid_off) AS monthly_sum
    FROM layoffs_staging2
    GROUP BY
        DATE_FORMAT(`date`, '%b %Y'),
        DATE_FORMAT(`date`, '%Y-%m')
),
rolling_total_of_layoff AS (
    SELECT
        `month`,
        month_order,
        monthly_sum,
        SUM(monthly_sum) OVER (ORDER BY month_order) AS rolling_total_layoffs
    FROM monthly_total_layoff
)
SELECT
    `month`,
    monthly_sum,
    rolling_total_layoffs
FROM rolling_total_of_layoff;



-- Yearly company layoff count

SELECT *
FROM layoffs_staging2;


SELECT 
DISTINCT(YEAR(`date`)) as `year`,
COUNT(DISTINCT(company)) as companies_laid_off
FROM layoffs_staging2
WHERE total_laid_off > 0
GROUP BY `year`;

SELECT COUNT(total_laid_off)
FROM layoffs_staging2
WHERE total_laid_off > 0;


-- Quaterly layoffs

SELECT YEAR(`date`) as `year`,
CONCAT('Q',QUARTER(`date`)) as `quarter`,
SUM(total_laid_off) as total_laid_off
FROM layoffs_staging2
WHERE total_laid_off > 0
GROUP BY `year`, `quarter`
ORDER BY `year`, `quarter`;


