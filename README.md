Global Tech Layoffs — Data Cleaning & Analytics

<p align="left">
  <img src="https://img.shields.io/badge/MySQL-4479A1?style=for-the-badge&logo=mysql&logoColor=white" />
  <img src="https://img.shields.io/badge/Python-3776AB?style=for-the-badge&logo=python&logoColor=white" />
  <img src="https://img.shields.io/badge/FastAPI-009688?style=for-the-badge&logo=fastapi&logoColor=white" />
  <img src="https://img.shields.io/badge/JavaScript-F7DF1E?style=for-the-badge&logo=javascript&logoColor=black" />
  <img src="https://img.shields.io/badge/SQL-336791?style=for-the-badge&logo=postgresql&logoColor=white" />
</p>

An end-to-end data analytics project exploring global technology layoffs from March 2020 to March 2023. The project transforms raw, inconsistent records into a validated dataset and uses SQL to uncover trends, patterns, and business insights.

Project Overview

The project follows a structured analytical workflow, from initial data exploration and cleaning to advanced business analytics and interactive data visualization.

Raw Data → Data Cleaning → Validation → EDA → Advanced Analytics → Interactive Dashboard

Dataset & Data Cleaning

The original dataset contained 2,361 records. After systematic cleaning and validation, 1,995 records were retained for analysis.

Metric	Result
Raw records	2,361
Cleaned records	1,995
Records removed	366
Retention rate	84.50%
Remaining duplicate groups	0

Key Operations:

* Duplicate identification and removal using window functions.
* Standardization of company, industry, and country values.
* Handling missing and NULL values.
* Date formatting and text corrections.
* Data-quality checks and validation.

Exploratory Data Analysis

Analyzed the cleaned dataset to understand global layoff patterns across multiple dimensions:

* Industry-wise and country-wise layoffs.
* Company-level layoff rankings.
* Monthly and yearly trends.
* Funding-stage analysis.
* Funding raised versus total layoffs.

Advanced Business Analytics

Applied advanced SQL techniques to investigate deeper business patterns:

* Layoff Concentration: Company rankings and cumulative contribution analysis.
* Year-over-Year Analysis: Annual changes and percentage comparisons.
* Workforce Reduction Severity: Distribution of layoffs by workforce percentage.
* Funding Analysis: Relationship between company funding and layoffs.
* Outlier Analysis: Identification of unusually large workforce reductions.
* Statistical Distribution: Mean, median, quartiles, and distribution analysis.

SQL Concepts: CTEs, Window Functions, Joins, Subqueries, CASE Statements, Aggregations, and Ranking Functions.

Interactive Web Application

Developed an interactive data-storytelling website to present analytical findings through visualizations and company-level exploration.

Features:

* Interactive world map and monthly layoff timeline.
* Industry and funding-stage breakdowns.
* Funding versus layoffs scatter plot.
* Pareto analysis and year-over-year comparisons.
* Workforce reduction severity and outlier analysis.
* Statistical distribution visualization.
* Searchable and sortable company explorer.
* Raw versus cleaned data comparison.

A FastAPI backend serves analytical results to the frontend through API endpoints.

Technology Stack

Category	Technologies
Database	MySQL, SQLite
Query Language	SQL
Backend	Python, FastAPI
Frontend	HTML, CSS, JavaScript
Tools	MySQL Workbench, VS Code
Version Control	Git, GitHub

Getting Started

1. Clone the repository

git clone https://github.com/Maany09/layoffs-data-cleaning-pipeline.git
cd layoffs-data-cleaning-pipeline

2. Install dependencies

pip install -r backend/requirements.txt

3. Initialize the dataset

python sql/seed_from_csv.py

4. Start the application

uvicorn backend.main:app --reload --port 8000

Open http://127.0.0.1:8000 in your browser

Author

Maany Ashit Kansara

Diploma in Computer Engineering
Government Polytechnic, Ahmedabad