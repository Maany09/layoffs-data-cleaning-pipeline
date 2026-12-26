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


-- Company Performance Segmentation

SELECT *
FROM layoffs_staging2;

WITH cte_1 as 
(
	SELECT company,
	MAX(funds_raised_millions) as funds_raised,
	SUM(total_laid_off) as total_layoff,
	ROUND(AVG(percentage_laid_off), 2) as avg_layoff_percentage
	FROM layoffs_staging2
	GROUP BY company
),
cte_2 as 
(
	SELECT funds_raised,
	company,
	total_layoff,
	avg_layoff_percentage,
		CASE
			WHEN funds_raised < 100 THEN 'Low'
			WHEN funds_raised >= 1000 THEN 'High'
			WHEN funds_raised BETWEEN 100 AND 999 THEN 'Medium'
            ELSE 'Unknown'
		END funding_category,
		
			CASE
				WHEN avg_layoff_percentage < 0.25 THEN 'Low'
				WHEN avg_layoff_percentage < 0.50 THEN 'Moderate'
				WHEN avg_layoff_percentage < 1.00 THEN 'High'
				WHEN avg_layoff_percentage = 1.00 THEN 'Critical'
				ELSE 'Unknown'
			END AS severity_category
	FROM cte_1
),
cte_3 as 
(
	SELECT funding_category,
    severity_category,
    COUNT(company) as companies
    FROM cte_2
    GROUP BY funding_category,severity_category
)

SELECT *
FROM cte_3;


-- Task 5: Industry Risk Analysis


SELECT *
FROM layoffs_staging2;


WITH cte_1 AS (
    SELECT
        company,
        industry,
        SUM(total_laid_off) AS total_layoffs,
        AVG(percentage_laid_off) AS avg_layoff_percentage,
        MAX(percentage_laid_off) AS max_layoff_percentage
    FROM layoffs_staging2
    WHERE company IS NOT NULL
      AND industry IS NOT NULL
    GROUP BY company, industry
),

cte_2 AS (
    SELECT
        industry,
        COUNT(DISTINCT company) AS companies,
        SUM(total_layoffs) AS total_layoffs,
        ROUND(AVG(avg_layoff_percentage) , 3) AS avg_layoff_percentage,
        SUM(CASE
                WHEN max_layoff_percentage = 1 THEN 1
                ELSE 0
            END) AS complete_layoffs
    FROM cte_1
    GROUP BY industry
),

cte_3 AS (
    SELECT
        industry,
        companies,
        total_layoffs,
        avg_layoff_percentage,
        complete_layoffs,
        ROUND(
            complete_layoffs * 100.0 / NULLIF(companies, 0),
            2
        ) AS complete_layoff_pct,
        DENSE_RANK() OVER (
            ORDER BY avg_layoff_percentage DESC
        ) AS industry_rank
    FROM cte_2
)

SELECT *
FROM cte_3
ORDER BY industry_rank;

-- Task 6 — Outlier Detection

SELECT *
FROM layoffs_staging2;

WITH cte_1 AS (
    SELECT
        company,
        SUM(total_laid_off) AS total_layoff
    FROM layoffs_staging2
    WHERE company IS NOT NULL
      AND total_laid_off IS NOT NULL
    GROUP BY company
),

cte_2 AS (
    SELECT
        AVG(total_layoff) AS avg_total_layoff,
        STDDEV_POP(total_layoff) AS std_deviation
    FROM cte_1
),

cte_3 AS (
    SELECT
        c1.company,
        c1.total_layoff,
        c2.avg_total_layoff,
        c2.std_deviation,
        c1.total_layoff - c2.avg_total_layoff AS deviation
    FROM cte_1 c1
    CROSS JOIN cte_2 c2
    WHERE c1.total_layoff >
          c2.avg_total_layoff + (2 * c2.std_deviation)
),

final_analysis AS (
    SELECT
        company,
        total_layoff,
        ROUND(avg_total_layoff, 2) AS overall_avg,
        ROUND(std_deviation, 2) AS std_deviation,
        ROUND(deviation, 2) AS deviation,
        DENSE_RANK() OVER (
            ORDER BY total_layoff DESC
        ) AS company_rank
    FROM cte_3
)

SELECT *
FROM final_analysis
ORDER BY company_rank;


-- Task 7 — Company Survival / Failure Patterns

SELECT *
FROM layoffs_staging2;


WITH cte_1 as
(
	SELECT company,
	SUM(total_laid_off) as total_layoff,
	MAX(funds_raised_millions) as total_funding,
	MAX(percentage_laid_off) as maximum_layoff_percentage
	FROM layoffs_staging2
	WHERE company IS NOT NULL
	GROUP BY company
),
cte_2 as 
(
	SELECT company,
			total_layoff,
			total_funding,
			 maximum_layoff_percentage,
		CASE
			WHEN maximum_layoff_percentage = 1 THEN 'Complete Workforce Layoff'
            WHEN maximum_layoff_percentage IS NOT NULL AND 
				maximum_layoff_percentage < 1 THEN 'Retained Workforce'
            else 'UNKNOWN'
        END AS company_status
    FROM cte_1
),
cte_3 as
(
	SELECT company_status,
    COUNT(*) as companies,
		ROUND(AVG(total_funding),2) as avg_fundings,
		 ROUND(AVG(total_layoff),2) as avg_layoffs
    FROM cte_2
    GROUP BY company_status
),
cte_4 as 
(
		SELECT *,
		ROUND(companies * 100 / SUM(companies) OVER(), 2) AS percentage_contribution
		FROM cte_3
)

SELECT *
FROM cte_4;

-- Task 8 — Multi-dimensional Company Ranking

SELECT *
FROM layoffs_staging2;


WITH company_metrics AS (
    SELECT
        company,
        MAX(industry) AS industry,
        MAX(stage) AS stage,
        MAX(funds_raised_millions) AS total_funding,
        SUM(total_laid_off) AS total_layoffs,
        ROUND(AVG(percentage_laid_off),3) AS avg_layoff_percentage
    FROM layoffs_staging2
    WHERE company IS NOT NULL
    GROUP BY company
),

company_ranking AS (
    SELECT
        company,
        industry,
        stage,
        total_funding,
        total_layoffs,
        avg_layoff_percentage,

        DENSE_RANK() OVER (
            ORDER BY total_layoffs DESC
        ) AS layoff_rank,

        DENSE_RANK() OVER (
            ORDER BY total_funding DESC
        ) AS funding_rank,

        DENSE_RANK() OVER (
            ORDER BY avg_layoff_percentage DESC
        ) AS severity_rank

    FROM company_metrics
),

final_ranking AS (
    SELECT
        *,
        layoff_rank + funding_rank + severity_rank
            AS combined_rank_score,

        DENSE_RANK() OVER (
            ORDER BY
                layoff_rank + funding_rank + severity_rank ASC
        ) AS overall_rank

    FROM company_ranking
)

SELECT *
FROM final_ranking
ORDER BY overall_rank, company;