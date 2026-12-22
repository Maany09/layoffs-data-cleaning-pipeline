-- Funding analysis


-- Funding vs Layoff severity

SELECT *
FROM layoffs_staging2;

SELECT company,
MAX(funds_raised_millions) funds_raised,
SUM(total_laid_off) total_layoff
FROM layoffs_staging2
WHERE total_laid_off > 0
AND funds_raised_millions IS NOT NULL
GROUP BY company
ORDER BY funds_raised DESC;


-- Funding-to-layoff severity comparison


SELECT company,
SUM(total_laid_off) as total_layoff,
MAX(funds_raised_millions) as funds_raised,
ROUND(SUM(total_laid_off) / MAX(funds_raised_millions), 2) as layoff_funding_ratio
FROM layoffs_staging2
WHERE total_laid_off IS NOT NULL
AND funds_raised_millions IS NOT NULL OR funds_raised_millions > 0
AND total_laid_off > 0
GROUP BY company
ORDER BY layoff_funding_ratio DESC;


-- Average funding by company stage

SELECT *
FROM layoffs_staging2;

WITH company_funding AS 
(
SELECT company,
stage,
MAX(funds_raised_millions) AS max_funding
FROM layoffs_staging2
WHERE funds_raised_millions IS NOT NULL
AND stage IS NOT NULL
AND company IS NOT NULL
GROUP BY company, stage
),
avg_funding AS 
(
SELECT stage,
ROUND(AVG(max_funding),2) AS avg_funding
FROM company_funding
GROUP BY stage
ORDER BY avg_funding DESC
)

SELECT *
FROM avg_funding;


-- Industry-wise Funding and Layoff Patterns

SELECT *
FROM layoffs_staging2;


WITH cte_1 AS (
    SELECT
        company,
        industry,
        MAX(funds_raised_millions) AS funds_raised,
        SUM(total_laid_off) AS total_layoffs,
        ROUND(AVG(total_laid_off), 2) AS avg_layoffs
    FROM layoffs_staging2
    WHERE company IS NOT NULL
      AND industry IS NOT NULL
    GROUP BY company, industry
),

cte_2 AS (
    SELECT
        industry,
        COUNT(DISTINCT company) AS companies,
        ROUND(AVG(funds_raised), 2) AS avg_funding,
        SUM(funds_raised) AS total_funding,
        SUM(total_layoffs) AS total_layoffs,
        ROUND(AVG(avg_layoffs), 2) AS avg_layoffs
    FROM cte_1
    WHERE funds_raised IS NOT NULL
    GROUP BY industry
),

cte_3 AS (
    SELECT *,
	DENSE_RANK() OVER (ORDER BY total_funding DESC) AS funding_rank
    FROM cte_2
)

SELECT
industry,
companies,
avg_funding,
total_layoffs,
avg_layoffs,
funding_rank
FROM cte_3
ORDER BY funding_rank;


-- High Funding, Complete Workforce Layoffs

SELECT *
FROM layoffs_staging2;

WITH cte_1 as
(
	SELECT company,
		MAX(funds_raised_millions) funds_raised,
		SUM(total_laid_off) total_layoffs,
		COUNT(*) as layoff_record
	FROM layoffs_staging2
	WHERE percentage_laid_off = 1
	AND funds_raised_millions IS NOT NULL
	GROUP BY company
),
cte_2 as 
(
SELECT *, 
DENSE_RANK() OVER(ORDER BY funds_raised desc) as funding_rank
FROM cte_1
)

SELECT *
FROM cte_2;


-- Funding Distribution and Company Ranking

SELECT *
FROM layoffs_staging2;

WITH cte_1 AS 
(
	SELECT company,
	MAX(funds_raised_millions) as total_funding
	FROM layoffs_staging2
    WHERE company IS NOT NULL
    AND funds_raised_millions IS NOT NULL
	GROUP BY company
),
cte_2 AS
(
SELECT 
	CASE
		WHEN total_funding > 100 THEN 'low'
        WHEN total_funding BETWEEN 100 AND 1000 THEN 'medium'
        WHEN total_funding < 1000 THEN 'high'
    END as funding_tier,
    COUNT(company) as companies
FROM cte_1
GROUP BY funding_tier
)

SELECT *,
ROUND(companies * 100.0 / SUM(companies) OVER(),2) AS company_percentage,
DENSE_RANK() OVER(ORDER BY companies DESC) AS tier_rank
FROM cte_2;


-- Funding vs. Layoff Correlation


SELECT *
FROM layoffs_staging2;

WITH company_metrics AS (
    SELECT
        company,
        MAX(funds_raised_millions) AS total_funding,
        SUM(total_laid_off) AS total_layoffs,
        AVG(percentage_laid_off) * 100 AS avg_layoff_percentage
    FROM layoffs_staging2
    GROUP BY company
    HAVING MAX(funds_raised_millions) > 0
       AND SUM(total_laid_off) > 0
),
funding_quartiles AS (
    SELECT
        *,
        NTILE(4) OVER (
            ORDER BY total_funding
        ) AS funding_quartile
    FROM company_metrics
),
quartile_summary AS (
    SELECT
        funding_quartile,
        COUNT(*) AS companies,
        ROUND(AVG(total_funding), 2) AS avg_funding,
        ROUND(AVG(total_layoffs), 2) AS avg_layoffs,
        ROUND(AVG(avg_layoff_percentage), 2) AS avg_layoff_percentage
    FROM funding_quartiles
    GROUP BY funding_quartile
)

SELECT
    *,
    DENSE_RANK() OVER (
        ORDER BY avg_layoffs DESC
    ) AS layoff_rank
FROM quartile_summary
ORDER BY funding_quartile;

