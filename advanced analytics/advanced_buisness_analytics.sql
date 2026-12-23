SELECT *
FROM layoffs_staging2;

-- Advanced Analytics — Task 1: Layoff Concentration Analysis

WITH cte_1 AS 
(
	SELECT company,
	SUM(total_laid_off) as total_layoff,
    DENSE_RANK() OVER(ORDER BY SUM(total_laid_off) DESC) ranking
	FROM layoffs_staging2
	WHERE total_laid_off IS NOT NULL
	GROUP BY company
),
cte_2 AS
(
	SELECT company,
    total_layoff,
    ranking,
    SUM(total_layoff) OVER() overall_total,
    SUM(total_layoff) OVER(ORDER BY SUM(total_layoff) DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) as cumulative_layoff
    FROM cte_1
    group by company
)

SELECT company,
    total_layoff,
    ranking,
ROUND(total_layoff /overall_total *100, 2) pct_contribution,
ROUND(cumulative_layoff / overall_total* 100 , 2) cumulative_pct
FROM cte_2
ORDER BY total_layoff DESC;


-- Advanced Analytics — Task 2: Layoff Severity Classification

SELECT *
FROM layoffs_staging2;


WITH cte_1 as 
(
	SELECT company,
		AVG(percentage_laid_off) as avg_layoff_pct,
		MAX(percentage_laid_off) max_layoff_pct
	FROM layoffs_staging2
	WHERE percentage_laid_off IS NOT NULL
	GROUP BY company
	),
cte_2 as 
(
SELECT company,
	avg_layoff_pct,
    max_layoff_pct,
    CASE 
		WHEN max_layoff_pct < 0.25 THEN 'Low'
        WHEN max_layoff_pct BETWEEN 0.25 AND 0.49 THEN 'Moderate'
		WHEN max_layoff_pct BETWEEN 0.50 AND 0.99 THEN 'High'
        WHEN max_layoff_pct = 1 THEN 'Critical'
    END AS severity_category
FROM cte_1
),
cte_3 as
(
	SELECT
    severity_category,
    COUNT(*) as companies
	FROM cte_2
    GROUP BY severity_category
)

SELECT severity_category,
companies,
ROUND(companies  * 100.0 / SUM(companies) OVER(), 2) AS company_percentage,
DENSE_RANK() OVER(ORDER BY companies DESC) AS severity_rank
FROM cte_3;


-- Advanced Analytics — Task 3: Year-over-Year Layoff Growth and Decline

SELECT *
FROM layoffs_staging2;

WITH cte_1 as 
(
	SELECT YEAR(`date`) as `year`,
	SUM(total_laid_off) as total_layoff,
	LAG(SUM(total_laid_off)) OVER(ORDER BY YEAR(`date`)) prev_year_layoff
	FROM layoffs_staging2
	GROUP BY `year`
),
cte_2 as 
(
	SELECT *,
    total_layoff - prev_year_layoff as difference,
    ROUND((total_layoff - prev_year_layoff)* 100.0 / prev_year_layoff,2) AS growth_pct
	FROM cte_1
),
cte_3 AS 
(
	SELECT *,
    CASE
		 WHEN difference > 0 THEN 'Growth'
         WHEN difference < 0 THEN 'Negative/Decline'
         WHEN difference = 0 THEN 'NO Change'
         WHEN difference IS NULL THEN 'NO DATA'
    END as trend
    FROM cte_2
)

SELECT `year`,
	total_layoff,
	prev_year_layoff,
	difference,
	growth_pct,
trend,
DENSE_RANK() OVER(ORDER BY growth_pct desc) ranking
FROM cte_3
ORDER BY `year` DESC;
