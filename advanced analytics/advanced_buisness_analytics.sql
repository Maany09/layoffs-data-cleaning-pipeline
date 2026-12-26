-- ============================================================================
-- Audited & Corrected Advanced Business Analytics Queries (MySQL 8+)
-- Source table: world_layoffs.layoffs_staging2
-- Preserves all 8 original analytical objectives & CTE structure.
-- Key fixes:
--   1. Task 1: Fixed broken column reference (total_laid_off -> total_layoff),
--      removed redundant GROUP BY violating ONLY_FULL_GROUP_BY, added
--      deterministic tie-breaker (company ASC) to cumulative window sum.
--   2. Task 2: Closed floating-point CASE gaps at (0.49, 0.50) and (0.99, 1.00)
--      using half-open intervals; added deterministic ORDER BY.
--   3. Task 3: Added WHERE date IS NOT NULL, NULLIF(prev_year_layoff, 0),
--      excluded baseline NULL growth_pct from DENSE_RANK(), flagged partial 2023.
--   4. Task 4: Removed premature ROUND(..., 2) before CASE classification,
--      closed funding gap in (999, 1000) via half-open intervals, added ORDER BY.
--   5. Task 5: Preserved company-equal-weighted industry risk logic, guarded
--      NULL avg_layoff_percentage in ranking, added deterministic ORDER BY.
--   6. Task 6: Preserved mean + 2 * STDDEV_POP outlier logic, added company
--      tie-breaker and explicit z-score for interpretability.
--   7. Task 7: Used 100.0 for floating-point percentage, unified 'Unknown' label,
--      guarded >= 1.0, added ORDER BY.
--   8. Task 8: Filtered to companies with ALL 3 metrics present so NULLs do not
--      distort ranks/combined score; replaced MAX(industry/stage) with primary
--      layoff-weighted industry/stage.
-- Note: MySQL default collation (utf8mb4_0900_ai_ci) groups 5 case-only
-- variants (Appgate, Bytedance, Clearco, Curefit, SalesLoft) -> 1,628 companies.
-- ============================================================================

USE world_layoffs;

-- ----------------------------------------------------------------------------
-- Task 1: Layoff Concentration Analysis
-- ----------------------------------------------------------------------------
WITH cte_1 AS (
    SELECT
        company,
        SUM(total_laid_off) AS total_layoff,
        DENSE_RANK() OVER (ORDER BY SUM(total_laid_off) DESC) AS ranking
    FROM layoffs_staging2
    WHERE company IS NOT NULL
      AND total_laid_off IS NOT NULL
    GROUP BY company
),
cte_2 AS (
    SELECT
        company,
        total_layoff,
        ranking,
        SUM(total_layoff) OVER () AS overall_total,
        SUM(total_layoff) OVER (
            ORDER BY total_layoff DESC, company ASC
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_layoff
    FROM cte_1
)
SELECT
    company,
    total_layoff,
    ranking,
    ROUND(total_layoff * 100.0 / NULLIF(overall_total, 0), 2) AS pct_contribution,
    ROUND(cumulative_layoff * 100.0 / NULLIF(overall_total, 0), 2) AS cumulative_pct
FROM cte_2
ORDER BY total_layoff DESC, company ASC;


-- ----------------------------------------------------------------------------
-- Task 2: Layoff Severity Classification (by peak layoff % per company)
-- ----------------------------------------------------------------------------
WITH cte_1 AS (
    SELECT
        company,
        AVG(percentage_laid_off) AS avg_layoff_pct,
        MAX(percentage_laid_off) AS max_layoff_pct
    FROM layoffs_staging2
    WHERE company IS NOT NULL
      AND percentage_laid_off IS NOT NULL
    GROUP BY company
),
cte_2 AS (
    SELECT
        company,
        avg_layoff_pct,
        max_layoff_pct,
        CASE
            WHEN max_layoff_pct < 0.25 THEN 'Low'
            WHEN max_layoff_pct < 0.50 THEN 'Moderate'
            WHEN max_layoff_pct < 1.00 THEN 'High'
            ELSE 'Critical'
        END AS severity_category
    FROM cte_1
),
cte_3 AS (
    SELECT
        severity_category,
        COUNT(*) AS companies
    FROM cte_2
    GROUP BY severity_category
)
SELECT
    severity_category,
    companies,
    ROUND(companies * 100.0 / NULLIF(SUM(companies) OVER (), 0), 2) AS company_percentage,
    DENSE_RANK() OVER (ORDER BY companies DESC) AS severity_rank
FROM cte_3
ORDER BY severity_rank, severity_category;


-- ----------------------------------------------------------------------------
-- Task 3: Year-over-Year Layoff Growth and Decline
-- ----------------------------------------------------------------------------
WITH cte_1 AS (
    SELECT
        YEAR(`date`) AS `year`,
        SUM(total_laid_off) AS total_layoff,
        LAG(SUM(total_laid_off)) OVER (ORDER BY YEAR(`date`)) AS prev_year_layoff,
        MAX(`date`) AS latest_date_in_year
    FROM layoffs_staging2
    WHERE `date` IS NOT NULL
    GROUP BY YEAR(`date`)
),
cte_2 AS (
    SELECT
        `year`,
        total_layoff,
        prev_year_layoff,
        latest_date_in_year,
        total_layoff - prev_year_layoff AS difference,
        ROUND((total_layoff - prev_year_layoff) * 100.0 / NULLIF(prev_year_layoff, 0), 2) AS growth_pct
    FROM cte_1
),
cte_3 AS (
    SELECT
        `year`,
        total_layoff,
        prev_year_layoff,
        difference,
        growth_pct,
        CASE
            WHEN latest_date_in_year < MAKEDATE(`year`, 365) AND `year` = 2023 THEN 1
            ELSE 0
        END AS is_partial_year,
        CASE
            WHEN difference > 0 THEN 'Growth'
            WHEN difference < 0 THEN 'Negative/Decline'
            WHEN difference = 0 THEN 'No Change'
            ELSE 'No Prior Year'
        END AS trend
    FROM cte_2
)
SELECT
    `year`,
    total_layoff,
    prev_year_layoff,
    difference,
    growth_pct,
    trend,
    is_partial_year,
    CASE
        WHEN growth_pct IS NOT NULL
        THEN DENSE_RANK() OVER (ORDER BY CASE WHEN growth_pct IS NULL THEN 1 ELSE 0 END, growth_pct DESC)
        ELSE NULL
    END AS ranking
FROM cte_3
ORDER BY `year` DESC;


-- ----------------------------------------------------------------------------
-- Task 4: Company Performance Segmentation (Funding Tier x Avg Severity)
-- ----------------------------------------------------------------------------
WITH cte_1 AS (
    SELECT
        company,
        MAX(funds_raised_millions) AS funds_raised,
        SUM(total_laid_off) AS total_layoff,
        AVG(percentage_laid_off) AS avg_layoff_percentage
    FROM layoffs_staging2
    WHERE company IS NOT NULL
    GROUP BY company
),
cte_2 AS (
    SELECT
        company,
        funds_raised,
        total_layoff,
        ROUND(avg_layoff_percentage, 4) AS avg_layoff_percentage,
        CASE
            WHEN funds_raised IS NULL THEN 'Unknown'
            WHEN funds_raised < 100 THEN 'Low'
            WHEN funds_raised < 1000 THEN 'Medium'
            ELSE 'High'
        END AS funding_category,
        CASE
            WHEN avg_layoff_percentage IS NULL THEN 'Unknown'
            WHEN avg_layoff_percentage < 0.25 THEN 'Low'
            WHEN avg_layoff_percentage < 0.50 THEN 'Moderate'
            WHEN avg_layoff_percentage < 1.00 THEN 'High'
            ELSE 'Critical'
        END AS severity_category
    FROM cte_1
),
cte_3 AS (
    SELECT
        funding_category,
        severity_category,
        COUNT(*) AS companies
    FROM cte_2
    GROUP BY funding_category, severity_category
)
SELECT
    funding_category,
    severity_category,
    companies
FROM cte_3
ORDER BY
    FIELD(funding_category, 'Low', 'Medium', 'High', 'Unknown'),
    FIELD(severity_category, 'Low', 'Moderate', 'High', 'Critical', 'Unknown');


-- ----------------------------------------------------------------------------
-- Task 5: Industry Risk Analysis (company-equal-weighted severity)
-- ----------------------------------------------------------------------------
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
      AND industry <> ''
    GROUP BY company, industry
),
cte_2 AS (
    SELECT
        industry,
        COUNT(DISTINCT company) AS companies,
        SUM(total_layoffs) AS total_layoffs,
        ROUND(AVG(avg_layoff_percentage), 3) AS avg_layoff_percentage,
        SUM(CASE WHEN max_layoff_percentage >= 1.0 THEN 1 ELSE 0 END) AS complete_layoffs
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
        ROUND(complete_layoffs * 100.0 / NULLIF(companies, 0), 2) AS complete_layoff_pct,
        CASE
            WHEN avg_layoff_percentage IS NOT NULL
            THEN DENSE_RANK() OVER (
                ORDER BY CASE WHEN avg_layoff_percentage IS NULL THEN 1 ELSE 0 END,
                         avg_layoff_percentage DESC
            )
            ELSE NULL
        END AS industry_rank
    FROM cte_2
)
SELECT *
FROM cte_3
ORDER BY CASE WHEN industry_rank IS NULL THEN 1 ELSE 0 END, industry_rank, industry;


-- ----------------------------------------------------------------------------
-- Task 6: Statistical Outlier Detection (> mean + 2 * STDDEV_POP)
-- ----------------------------------------------------------------------------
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
        c1.total_layoff - c2.avg_total_layoff AS deviation,
        (c1.total_layoff - c2.avg_total_layoff) / NULLIF(c2.std_deviation, 0) AS z_score
    FROM cte_1 c1
    CROSS JOIN cte_2 c2
    WHERE c1.total_layoff > c2.avg_total_layoff + (2 * c2.std_deviation)
),
final_analysis AS (
    SELECT
        company,
        total_layoff,
        ROUND(avg_total_layoff, 2) AS overall_avg,
        ROUND(std_deviation, 2) AS std_deviation,
        ROUND(deviation, 2) AS deviation,
        ROUND(z_score, 2) AS z_score,
        DENSE_RANK() OVER (ORDER BY total_layoff DESC) AS company_rank
    FROM cte_3
)
SELECT *
FROM final_analysis
ORDER BY company_rank, company;


-- ----------------------------------------------------------------------------
-- Task 7: Company Survival / Failure Patterns
-- ----------------------------------------------------------------------------
WITH cte_1 AS (
    SELECT
        company,
        SUM(total_laid_off) AS total_layoff,
        MAX(funds_raised_millions) AS total_funding,
        MAX(percentage_laid_off) AS maximum_layoff_percentage
    FROM layoffs_staging2
    WHERE company IS NOT NULL
    GROUP BY company
),
cte_2 AS (
    SELECT
        company,
        total_layoff,
        total_funding,
        maximum_layoff_percentage,
        CASE
            WHEN maximum_layoff_percentage >= 1.0 THEN 'Complete Workforce Layoff'
            WHEN maximum_layoff_percentage IS NOT NULL AND maximum_layoff_percentage < 1.0 THEN 'Retained Workforce'
            ELSE 'Unknown'
        END AS company_status
    FROM cte_1
),
cte_3 AS (
    SELECT
        company_status,
        COUNT(*) AS companies,
        ROUND(AVG(total_funding), 2) AS avg_fundings,
        ROUND(AVG(total_layoff), 2) AS avg_layoffs
    FROM cte_2
    GROUP BY company_status
),
cte_4 AS (
    SELECT
        company_status,
        companies,
        avg_fundings,
        avg_layoffs,
        ROUND(companies * 100.0 / NULLIF(SUM(companies) OVER (), 0), 2) AS percentage_contribution
    FROM cte_3
)
SELECT *
FROM cte_4
ORDER BY companies DESC;


-- ----------------------------------------------------------------------------
-- Task 8: Multi-dimensional Company Ranking (complete-metric cohort only)
-- ----------------------------------------------------------------------------
WITH primary_meta AS (
    SELECT
        company,
        industry,
        stage,
        ROW_NUMBER() OVER (
            PARTITION BY company
            ORDER BY SUM(COALESCE(total_laid_off, 0)) DESC, COUNT(*) DESC
        ) AS rn
    FROM layoffs_staging2
    WHERE company IS NOT NULL
    GROUP BY company, industry, stage
),
company_metrics AS (
    SELECT
        lc.company,
        pm.industry,
        pm.stage,
        MAX(lc.funds_raised_millions) AS total_funding,
        SUM(lc.total_laid_off) AS total_layoffs,
        ROUND(AVG(lc.percentage_laid_off), 3) AS avg_layoff_percentage
    FROM layoffs_staging2 lc
    LEFT JOIN primary_meta pm
        ON pm.company = lc.company AND pm.rn = 1
    WHERE lc.company IS NOT NULL
    GROUP BY lc.company, pm.industry, pm.stage
    HAVING MAX(lc.funds_raised_millions) IS NOT NULL
       AND SUM(lc.total_laid_off) IS NOT NULL
       AND AVG(lc.percentage_laid_off) IS NOT NULL
),
company_ranking AS (
    SELECT
        company,
        industry,
        stage,
        total_funding,
        total_layoffs,
        avg_layoff_percentage,
        DENSE_RANK() OVER (ORDER BY total_layoffs DESC) AS layoff_rank,
        DENSE_RANK() OVER (ORDER BY total_funding DESC) AS funding_rank,
        DENSE_RANK() OVER (ORDER BY avg_layoff_percentage DESC) AS severity_rank
    FROM company_metrics
),
final_ranking AS (
    SELECT
        company,
        industry,
        stage,
        total_funding,
        total_layoffs,
        avg_layoff_percentage,
        layoff_rank,
        funding_rank,
        severity_rank,
        layoff_rank + funding_rank + severity_rank AS combined_rank_score,
        DENSE_RANK() OVER (
            ORDER BY layoff_rank + funding_rank + severity_rank ASC
        ) AS overall_rank
    FROM company_ranking
)
SELECT *
FROM final_ranking
ORDER BY overall_rank, combined_rank_score, company;
