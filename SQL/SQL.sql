
-- Create the database

CREATE DATABASE ikea_gifting;
USE ikea_gifting;



-- Check MySQL import settings
SHOW GLOBAL VARIABLES LIKE 'local_infile';

-- local_infile id OFF
SET GLOBAL local_infile = 1;

SHOW GLOBAL VARIABLES LIKE 'local_infile';

USE ikea_gifting;

SHOW SESSION VARIABLES LIKE 'local_infile';

SELECT COUNT(*) AS current_records
FROM online_retail_raw;

LOAD DATA LOCAL INFILE
'C:/Users/atike/OneDrive/Desktop/IKEA/Data/Raw/online_retail_II page 1.csv'

INTO TABLE online_retail_raw

CHARACTER SET latin1

FIELDS TERMINATED BY ','
ENCLOSED BY '"'

LINES TERMINATED BY '\r\n'

IGNORE 1 ROWS

(
    Invoice,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    Price,
    Customer_ID,
    Country
);

SELECT COUNT(*) AS total_records
FROM online_retail_raw;
LOAD DATA LOCAL INFILE
'C:/Users/atike/OneDrive/Desktop/IKEA/Data/Raw/online_retail_II page 2.csv'

INTO TABLE online_retail_raw

CHARACTER SET latin1

FIELDS TERMINATED BY ','
ENCLOSED BY '"'

LINES TERMINATED BY '\r\n'

IGNORE 1 ROWS

(
    Invoice,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    Price,
    Customer_ID,
    Country
);

-- Both CSV files imported into one MySQL table, with 1,067,371 records.
SELECT COUNT(*) AS total_records
FROM online_retail_raw;

SELECT *
FROM ikea_gifting.online_retail_raw
LIMIT 10;

-- the DESCRIBE command is used to view the structure of a table.
DESCRIBE ikea_gifting.online_retail_raw;

USE ikea_gifting;

SELECT
    COUNT(*) AS total_records,
    MIN(InvoiceDate) AS earliest_date,
    MAX(InvoiceDate) AS latest_date
FROM online_retail_raw;

-- Data quality inspection:check how many records have missing values in important columns.

SELECT
    COUNT(*) AS total_rows,
    SUM(Customer_ID IS NULL OR TRIM(Customer_ID) = '') AS missing_customer_ids,
    SUM(Invoice IS NULL OR TRIM(Invoice) = '') AS missing_invoices,
    SUM(Description IS NULL OR TRIM(Description) = '') AS missing_descriptions,
    SUM(Quantity IS NULL OR TRIM(Quantity) = '') AS missing_quantities,
    SUM(Price IS NULL OR TRIM(Price) = '') AS missing_prices
FROM ikea_gifting.online_retail_raw;


-- Identify cancelled transactions and invalid values
-- 1.cancelled invoices 2.Negative quantities 3.Negative prices.
SELECT
    SUM(Invoice LIKE 'C%') AS cancelled_invoices,
    SUM(CAST(Quantity AS SIGNED) < 0) AS negative_quantities,
    SUM(CAST(Price AS DECIMAL(10,2)) < 0) AS negative_prices
FROM ikea_gifting.online_retail_raw;


-- Understand negative quantities and prices:
-- Before removing anything, let's inspect some examples to understand the records.

SELECT
    Invoice,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    Price,
    Customer_ID,
    Country
FROM ikea_gifting.online_retail_raw
WHERE
    CAST(Quantity AS SIGNED) < 0
    OR CAST(Price AS DECIMAL(10,2)) < 0
LIMIT 20;


-- Separate cancelled and non-cancelled negative quantities
SELECT
    CASE
        WHEN Invoice LIKE 'C%' THEN 'Cancelled Invoice'
        ELSE 'Non-Cancelled Invoice'
    END AS transaction_type,
    COUNT(*) AS total_records
FROM ikea_gifting.online_retail_raw
WHERE CAST(Quantity AS SIGNED) < 0
GROUP BY transaction_type;

-- Inspect negative prices

SELECT *
FROM ikea_gifting.online_retail_raw
WHERE CAST(Price AS DECIMAL(10,2)) < 0;

-- Check for duplicates 
SELECT
    Invoice,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    Price,
    Customer_ID,
    Country,
    COUNT(*) AS duplicate_count
FROM ikea_gifting.online_retail_raw
GROUP BY
    Invoice,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    Price,
    Customer_ID,
    Country
HAVING COUNT(*) > 1
ORDER BY duplicate_count DESC
LIMIT 20;

-- Calculate the total duplicate records
SELECT
    COUNT(*) AS duplicate_groups,
    SUM(duplicate_count) AS total_duplicate_rows,
    SUM(duplicate_count - 1) AS extra_duplicate_rows
FROM (
    SELECT COUNT(*) AS duplicate_count
    FROM ikea_gifting.online_retail_raw
    GROUP BY
        Invoice,
        StockCode,
        Description,
        Quantity,
        InvoiceDate,
        Price,
        Customer_ID,
        Country
    HAVING COUNT(*) > 1
) AS duplicates;

-- Check missing descriptions

SELECT
    COUNT(*) AS missing_description_rows,
    COUNT(DISTINCT StockCode) AS affected_products,
    COUNT(DISTINCT Invoice) AS affected_invoices
FROM ikea_gifting.online_retail_raw
WHERE Description IS NULL
   OR TRIM(Description) = '';
   
   -- inspect the actual rows with missing product descriptions. 
   
   SELECT
    Invoice,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    Price,
    Customer_ID,
    Country
FROM ikea_gifting.online_retail_raw
WHERE Description IS NULL
   OR TRIM(Description) = ''
LIMIT 20;

-- Analyse missing descriptions by transaction characteristics
SELECT
    COUNT(*) AS total_missing_descriptions,

    SUM(Customer_ID IS NULL OR TRIM(Customer_ID) = '')
        AS missing_customer_ids,

    SUM(CAST(Price AS DECIMAL(10,2)) = 0)
        AS zero_price_records,

    SUM(CAST(Quantity AS SIGNED) < 0)
        AS negative_quantity_records,

    SUM(CAST(Quantity AS SIGNED) > 0)
        AS positive_quantity_records

FROM ikea_gifting.online_retail_raw
WHERE Description IS NULL
   OR TRIM(Description) = '';
   
   -- Check zero and negative prices
   SELECT
    COUNT(*) AS zero_price_records
FROM ikea_gifting.online_retail_raw
WHERE CAST(Price AS DECIMAL(10,2)) = 0;

-- Inspect zero-price records with valid descriptions
SELECT
    Invoice,
    StockCode,
    Description,
    Quantity,
    InvoiceDate,
    Price,
    Customer_ID,
    Country
FROM ikea_gifting.online_retail_raw
WHERE CAST(Price AS DECIMAL(10,2)) = 0
  AND Description IS NOT NULL
  AND TRIM(Description) <> ''
LIMIT 20;

-- Check the date range by year
SELECT
    YEAR(STR_TO_DATE(InvoiceDate, '%d-%m-%Y %H:%i')) AS sales_year,
    COUNT(*) AS total_records,
    COUNT(DISTINCT Invoice) AS total_invoices
FROM ikea_gifting.online_retail_raw
GROUP BY sales_year
ORDER BY sales_year;

-- Finalize duplicate analysis
-- We identified repeated transaction combinations earlier, 
-- but haven't calculated the total number of extra duplicate rows.

SELECT
    COUNT(*) AS duplicate_groups,
    SUM(duplicate_count) AS total_duplicate_rows,
    SUM(duplicate_count - 1) AS extra_duplicate_rows
FROM (
    SELECT COUNT(*) AS duplicate_count
    FROM ikea_gifting.online_retail_raw
    GROUP BY
        Invoice,
        StockCode,
        Description,
        Quantity,
        InvoiceDate,
        Price,
        Customer_ID,
        Country
    HAVING COUNT(*) > 1
) AS duplicates;

-- Create the cleaned sales table
USE ikea_gifting;

CREATE TABLE cleaned_sales AS
SELECT DISTINCT
    Invoice,
    StockCode,
    Description,
    CAST(Quantity AS SIGNED) AS Quantity,
    STR_TO_DATE(InvoiceDate, '%d-%m-%Y %H:%i') AS InvoiceDate,
    CAST(Price AS DECIMAL(10,2)) AS Price,
    NULLIF(TRIM(Customer_ID), '') AS Customer_ID,
    Country,
    CAST(Quantity AS SIGNED) *
    CAST(Price AS DECIMAL(10,2)) AS Revenue
FROM online_retail_raw
WHERE Invoice NOT LIKE 'C%'
  AND CAST(Quantity AS SIGNED) > 0
  AND CAST(Price AS DECIMAL(10,2)) > 0;
  
  -- Check cleaned record count
  
  SELECT
    COUNT(*) AS cleaned_records,
    COUNT(DISTINCT Invoice) AS unique_invoices,
    SUM(Revenue) AS total_revenue
FROM ikea_gifting.cleaned_sales;

-- Verify the data types

DESCRIBE ikea_gifting.cleaned_sales;

-- Validate the cleaned records
SELECT
    COUNT(*) AS cleaned_records,
    COUNT(DISTINCT Invoice) AS unique_invoices,
    SUM(Revenue) AS total_revenue
FROM ikea_gifting.cleaned_sales;

-- --------------------------------------------------------------------------------------

-- Customer-Level Analysis (SQL) Stage2:

-- Create customer-level summary
CREATE TABLE customer_summary AS
SELECT
    Customer_ID,
    SUM(Revenue) AS Total_Revenue,
    COUNT(DISTINCT Invoice) AS Purchase_Frequency,
    MAX(InvoiceDate) AS Last_Purchase_Date,
    SUM(Quantity) AS Total_Quantity
FROM ikea_gifting.cleaned_sales
WHERE Customer_ID IS NOT NULL
  AND TRIM(Customer_ID) <> ''
GROUP BY Customer_ID;

-- Step 2: Validate customer summary
SELECT
    COUNT(*) AS total_customers,
    SUM(Total_Revenue) AS overall_customer_revenue,
    AVG(Total_Revenue) AS average_customer_revenue
FROM ikea_gifting.customer_summary;

-- Identify the top 10 customers by revenue

SELECT
    Customer_ID,
    Total_Revenue,
    Purchase_Frequency,
    Last_Purchase_Date,
    Total_Quantity
FROM ikea_gifting.customer_summary
ORDER BY Total_Revenue DESC
LIMIT 10;

-- Step 3: Revenue reconciliation
SELECT
    (SELECT SUM(Revenue)
     FROM ikea_gifting.cleaned_sales) AS cleaned_sales_revenue,

    (SELECT SUM(Total_Revenue)
     FROM ikea_gifting.customer_summary) AS customer_summary_revenue,

    (SELECT COUNT(*)
     FROM ikea_gifting.cleaned_sales) AS cleaned_sales_rows,

    (SELECT COUNT(*)
     FROM ikea_gifting.customer_summary) AS total_customers;
     
-- Step 4: Identify your most frequent customers

SELECT
    Customer_ID,
    Purchase_Frequency,
    Total_Revenue,
    Last_Purchase_Date,
    Total_Quantity
FROM ikea_gifting.customer_summary
ORDER BY Purchase_Frequency DESC
LIMIT 10;

-- Step 5: Find the latest purchase date

SELECT
    MAX(InvoiceDate) AS analysis_date,
    MIN(InvoiceDate) AS first_purchase_date,
    COUNT(DISTINCT Customer_ID) AS total_customers
FROM ikea_gifting.cleaned_sales
WHERE Customer_ID IS NOT NULL
  AND TRIM(Customer_ID) <> '';
  
  -- Step 6: Check customer summary quality
SELECT
    COUNT(*) AS total_customers,
    SUM(Total_Revenue IS NULL) AS missing_revenue,
    SUM(Purchase_Frequency IS NULL) AS missing_frequency,
    SUM(Last_Purchase_Date IS NULL) AS missing_last_purchase_date,
    SUM(Total_Quantity IS NULL) AS missing_quantity,
    SUM(Total_Revenue <= 0) AS non_positive_revenue
FROM ikea_gifting.customer_summary;


-- Export customer summary from MySQL

SELECT *
FROM ikea_gifting.customer_summary;

select count(*) from ikea_gifting.customer_summary;

SELECT *
FROM ikea_gifting.customer_summary
LIMIT 10000;
