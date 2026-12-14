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


-- Remove unwanted spaces from data

SELECT *
FROM layoffs_staging2;

SELECT 
TRIM(company),
TRIM(industry)
FROM layoffs_staging2;

UPDATE layoffs_staging2
SET company = TRIM(company);


UPDATE layoffs_staging2
SET industry = TRIM(industry);


-- Standardizing Names

SELECT *
FROM layoffs_staging2;

SELECT TRIM(TRAILING '.' FROM country)
FROM layoffs_staging2
ORDER BY country;

SELECT distinct industry
FROM layoffs_staging2
ORDER BY industry;

UPDATE layoffs_staging2
SET industry = 'Crypto Currency'
WHERE industry LIKE 'Crypto%';


SELECT DISTINCT country
FROM layoffs_staging2
ORDER BY country;

-- DATE FORMATTING

SELECT DISTINCT `date`
FROM layoffs_staging2;

DESCRIBE layoffs_staging2;

UPDATE layoffs_staging2
SET `date` = STR_TO_DATE(`date`, '%m/%d/%Y');

ALTER TABLE layoffs_staging2
MODIFY COLUMN `date` DATE;


-- Handling NULL and MISSING values and Populating data

SELECT *
FROM layoffs_staging2;

SELECT *
FROM layoffs_staging2
WHERE industry IS NULL;

SELECT *
FROM layoffs_staging2
WHERE total_laid_off IS NULL;


SELECT *
FROM layoffs_staging2
WHERE total_laid_off IS NULL
AND percentage_laid_off IS NULL
ORDER BY company;


SELECT *
FROM layoffs_staging2
WHERE industry IS NULL OR industry = '';

SELECT *
FROM layoffs_staging2
WHERE company LIKE 'Airbnb%';

UPDATE layoffs_staging2
SET industry = 'Travel'
WHERE company LIKE 'Airbnb';

SELECT *
FROM layoffs_staging2
WHERE company LIKE 'Carvana%';

UPDATE layoffs_staging2
SET industry = 'Transportation'
WHERE company LIKE 'Carvana';

SELECT *
FROM layoffs_staging2
WHERE company LIKE 'Juul%';

UPDATE layoffs_staging2
SET industry = 'Consumer'
WHERE company = 'Juul';

UPDATE layoffs_staging2
SET industry = 'eGambling'
WHERE company LIKE 'Bally%';

SELECT *
FROM layoffs_staging2
WHERE company LIKE 'Bally%';

SELECT *
FROM layoffs_staging2
WHERE stage IS NULL OR stage = '';

SELECT *
FROM layoffs_staging2;

SELECT *
FROM layoffs_staging2
WHERE industry LIKE 'Market%';
UPDATE layoffs_staging2
SET stage = 'Series C'
WHERE company = 'Gatherly';

DELETE
FROM layoffs_staging2
WHERE total_laid_off IS NULL
AND percentage_laid_off IS NULL;


SELECT * 
FROM layoffs_staging2
WHERE total_laid_off IS NULL
AND percentage_laid_off IS NOT NULL;

SELECT * 
FROM layoffs_staging2
WHERE total_laid_off IS NOT NULL
AND percentage_laid_off IS NULL;

UPDATE layoffs_staging2
SET percentage_laid_off = 0.15
WHERE company = 'Groupon';



SELECT *
FROM layoffs_staging2
WHERE DATE IS NULL;

SELECT *
FROM layoffs_staging2
WHERE total_laid_off = 500;

UPDATE layoffs_staging2
SET `date` = '2023-01-25'
WHERE company = 'Blackbaud';


SELECT count(*)
FROM layoffs_staging2
WHERE funds_raised_millions IS NULL;

SELECT company, location, industry, total_laid_off, funds_raised_millions
FROM layoffs_staging2
WHERE company LIKE 'A%';



-- Check empty strings

SELECT DISTINCT location
FROM layoffs_staging2
ORDER BY location;

SELECT *
FROM layoffs_staging2
WHERE location LIKE '%dorf';

UPDATE layoffs_staging2
SET location = 'Dusseldorf'
WHERE location = 'DÃ¼sseldorf';

UPDATE layoffs_staging2
SET location = 'Florianopolis'
WHERE location = 'FlorianÃ³polis';


SELECT DISTINCT location
FROM layoffs_staging2
ORDER BY location;

SELECT stage
FROM layoffs_staging2
WHERE stage = '';


SELECT DISTINCT stage
FROM layoffs_staging2;

SELECT *
FROM layoffs_staging2
WHERE stage IS NULL;

SELECT *
FROM layoffs_staging2
WHERE location LIKE 'Lon%';

UPDATE layoffs_staging2
SET stage = 'Unknown'
WHERE company = 'Zapp';


ALTER TABLE layoffs_staging2
DROP COLUMN row_num;

SELECT *
FROM layoffs_staging2;