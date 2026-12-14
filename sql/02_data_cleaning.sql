-- DATA CLEANING


-- remove duplicates

DROP TABLE IF EXISTS layoffs_staging;
CREATE TABLE layoffs_staging
LIKE layoffs;

INSERT INTO layoffs_staging
SELECT *
FROM layoffs;


SELECT *
FROM layoffs_staging;


WITH cte_remove_duplicates AS
(
	SELECT *,
	ROW_NUMBER() OVER (PARTITION BY company,
	location, industry, total_laid_off,
	percentage_laid_off, `date`, stage,
	country, funds_raised_millions) AS row_num
	FROM world_layoffs.layoffs_staging
)

SELECT *
FROM cte_remove_duplicates
WHERE row_num > 1;
 
 
CREATE TABLE layoffs_staging2 AS 
SELECT *,
ROW_NUMBER() OVER (PARTITION BY company, location, industry, total_laid_off,
                        percentage_laid_off, `date`, stage,
                        country, funds_raised_millions) AS row_num
                        FROM world_layoffs.layoffs_staging;



SELECT *
FROM layoffs_staging2
WHERE row_num > 1;

DELETE 
FROM layoffs_staging2
WHERE row_num > 1; 

