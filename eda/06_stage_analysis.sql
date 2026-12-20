-- Stage analysis



SELECT DISTINCT(stage),
SUM(total_laid_off) total_layoff
FROM layoffs_staging2
GROUP BY stage
ORDER BY total_layoff DESC;


-- Companies affected by layoffs

SELECT stage,
COUNT(DISTINCT(company)) AS companies_affected
FROM layoffs_staging2
WHERE total_laid_off > 0
GROUP BY stage
ORDER BY companies_affected DESC;

-- AVG LAYOFFS BY COMPANY STAGES

SELECT *
FROM layoffs_staging2;

SELECT stage,
AVG(total_laid_off) avg_total_layoff
FROM layoffs_staging2
WHERE stage IS NOT NULL
AND total_laid_off IS NOT NULL
GROUP BY stage
ORDER BY avg_total_layoff desc;

-- Yearly layoffs by company stage

SELECT stage,
YEAR(`date`) `year`,
SUM(total_laid_off) total_layoff
FROM layoffs_staging2
WHERE `date` IS NOT NULL
AND total_laid_off AND stage is not null
GROUP BY stage,
		 YEAR(`date`)
ORDER BY stage asc,
		 `year` asc;
   
   
   
-- Highest single-record layoffs by stage

SELECT stage,
MAX(total_laid_off) maximum_layoff
FROM layoffs_staging2
GROUP BY stage
ORDER BY maximum_layoff DESC;

SELECT stage,
MAX(total_laid_off) maximum_layoff
FROM layoffs_staging2
GROUP BY stage
ORDER BY maximum_layoff DESC
LIMIT 5;

-- Ranking company stages by total layoffs

SELECT stage,
SUM(total_laid_off) total_layoff,
DENSE_RANK() OVER(ORDER BY SUM(total_laid_off) DESC) `rank`
FROM layoffs_staging2
WHERE stage IS NOT NULL AND total_laid_off IS NOT NULL
GROUP BY stage;

-- Layoff severity by company stage

SELECT *
FROM layoffs_staging2;

SELECT stage,
SUM(CASE
	WHEN percentage_laid_off < 0.25 THEN 1
    ELSE 0
END) AS low,

SUM(CASE 
	WHEN percentage_laid_off BETWEEN 0.25 AND 0.49 THEN 1
    ELSE 0
END) AS moderate,

SUM(CASE 
	WHEN percentage_laid_off >= 0.5 THEN 1
    ELSE 0
END) AS high
FROM layoffs_staging2
WHERE percentage_laid_off IS NOT NULL
AND stage IS NOT NULL
GROUP BY stage
ORDER BY stage;


-- Percentage of total layoffs by company stage

SELECT *
FROM layoffs_staging2;


WITH cte_1 as (
	SELECT stage,
	SUM(total_laid_off) total_layoff
	FROM layoffs_staging2
	GROUP BY stage
),
cte_2 as 
(
	SELECT SUM(total_layoff) as overall_total
    FROM cte_1
)

SELECT stage,
total_layoff,
ROUND((total_layoff/overall_total) * 100,1) as contribution_percent
FROM cte_1
CROSS JOIN cte_2
ORDER BY contribution_percent DESC;

-- Layoff contribution within each year

SELECT *
FROM layoffs_staging2;


WITH total_layoff as
(
	SELECT stage,
    YEAR(`date`) as `year`,
	SUM(total_laid_off) total_layoff_param
	FROM layoffs_staging2
    WHERE stage IS NOT NULL AND
    `date` IS NOT NULL AND
    total_laid_off IS NOT NULL
	GROUP BY stage, `year`
),
overall_layoffs as
(
	SELECT `year`,
    SUM(total_layoff_param) as total_layoff_by_year
	FROM total_layoff
    GROUP BY `year`
)

SELECT total_layoff.`year`,
stage,
total_layoff_param,
ROUND(total_layoff_param/total_layoff_by_year * 100,2) AS contribution_percent
FROM total_layoff
INNER JOIN overall_layoffs
ON total_layoff.`year` = overall_layoffs.`year`
ORDER BY overall_layoffs.`year` asc, contribution_percent desc;
