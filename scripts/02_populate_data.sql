-- ============================================================
-- Script: 02_populate_data.sql
-- Purpose: Populate SalesDB with 200,000+ realistic records
-- Author: Aditya Kunwar
-- Note: Uses set-based operations for performance (avoid cursors)
-- ============================================================

USE SalesDB;
GO

SET NOCOUNT ON;

-- ============================================================
-- STEP 1: Insert 10,000 Customers
-- ============================================================
PRINT 'Inserting Customers...';

;WITH CTE_Numbers AS (
    SELECT TOP 10000 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.objects a CROSS JOIN sys.objects b
)
INSERT INTO dbo.Customers (FullName, Email, Phone, City, State, Country)
SELECT
    CONCAT('Customer_', n) AS FullName,
    CONCAT('customer', n, '@email.com') AS Email,
    CONCAT('+91-9', RIGHT('0000000000' + CAST(n * 7 AS VARCHAR), 9)) AS Phone,
    CASE (n % 10)
        WHEN 0 THEN 'Mumbai'    WHEN 1 THEN 'Delhi'
        WHEN 2 THEN 'Bangalore' WHEN 3 THEN 'Hyderabad'
        WHEN 4 THEN 'Chennai'   WHEN 5 THEN 'Pune'
        WHEN 6 THEN 'Kolkata'   WHEN 7 THEN 'Ahmedabad'
        WHEN 8 THEN 'Jaipur'    ELSE 'Surat'
    END AS City,
    CASE (n % 5)
        WHEN 0 THEN 'Maharashtra' WHEN 1 THEN 'Delhi NCR'
        WHEN 2 THEN 'Karnataka'   WHEN 3 THEN 'Telangana'
        ELSE 'Tamil Nadu'
    END AS State,
    'India' AS Country
FROM CTE_Numbers;

PRINT CONCAT('Customers inserted: ', @@ROWCOUNT);
GO

-- ============================================================
-- STEP 2: Insert 500 Products
-- ============================================================
PRINT 'Inserting Products...';

;WITH CTE_Numbers AS (
    SELECT TOP 500 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.objects a CROSS JOIN sys.objects b
)
INSERT INTO dbo.Products (ProductName, Category, SKU, UnitPrice, CostPrice)
SELECT
    CONCAT(
        CASE (n % 10)
            WHEN 0 THEN 'Premium ' WHEN 1 THEN 'Elite '
            WHEN 2 THEN 'Standard ' WHEN 3 THEN 'Pro '
            WHEN 4 THEN 'Ultra ' WHEN 5 THEN 'Basic '
            WHEN 6 THEN 'Advanced ' WHEN 7 THEN 'Smart '
            WHEN 8 THEN 'Eco ' ELSE 'Classic '
        END,
        CASE (n % 8)
            WHEN 0 THEN 'Laptop' WHEN 1 THEN 'Mobile Phone'
            WHEN 2 THEN 'Tablet' WHEN 3 THEN 'Headphones'
            WHEN 4 THEN 'Camera' WHEN 5 THEN 'Smartwatch'
            WHEN 6 THEN 'Speaker' ELSE 'Monitor'
        END,
        ' ', n
    ) AS ProductName,
    CASE (n % 6)
        WHEN 0 THEN 'Electronics' WHEN 1 THEN 'Accessories'
        WHEN 2 THEN 'Computers' WHEN 3 THEN 'Mobile'
        WHEN 4 THEN 'Audio' ELSE 'Wearables'
    END AS Category,
    CONCAT('SKU-', RIGHT('0000' + CAST(n AS VARCHAR), 4)) AS SKU,
    CAST((n % 50 + 1) * 199.99 AS DECIMAL(10,2)) AS UnitPrice,
    CAST((n % 50 + 1) * 120.00 AS DECIMAL(10,2)) AS CostPrice
FROM CTE_Numbers;

PRINT CONCAT('Products inserted: ', @@ROWCOUNT);
GO

-- ============================================================
-- STEP 3: Insert Inventory (all products, 3 warehouses each)
-- ============================================================
PRINT 'Inserting Inventory...';

INSERT INTO dbo.Inventory (ProductID, WarehouseCode, Quantity, ReorderLevel)
SELECT
    p.ProductID,
    w.WarehouseCode,
    ABS(CHECKSUM(NEWID())) % 500 + 20 AS Quantity,
    50 AS ReorderLevel
FROM dbo.Products p
CROSS JOIN (
    SELECT 'WH-MUM' AS WarehouseCode UNION ALL
    SELECT 'WH-DEL' UNION ALL
    SELECT 'WH-BLR'
) w;

PRINT CONCAT('Inventory records inserted: ', @@ROWCOUNT);
GO

-- ============================================================
-- STEP 4: Insert 50,000 Orders
-- ============================================================
PRINT 'Inserting Orders (50,000)...';

;WITH CTE_Numbers AS (
    SELECT TOP 50000 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.objects a CROSS JOIN sys.objects b CROSS JOIN sys.objects c
)
INSERT INTO dbo.Orders (CustomerID, OrderDate, TotalAmount, DiscountAmount, TaxAmount, Status, Channel)
SELECT
    (n % 10000) + 1 AS CustomerID,
    DATEADD(DAY, -(n % 730), GETUTCDATE()) AS OrderDate,
    CAST((n % 200 + 1) * 499.99 AS DECIMAL(12,2)) AS TotalAmount,
    CAST((n % 5) * 50.00 AS DECIMAL(10,2)) AS DiscountAmount,
    CAST((n % 200 + 1) * 499.99 * 0.18 AS DECIMAL(10,2)) AS TaxAmount,
    CASE (n % 5)
        WHEN 0 THEN 'Delivered' WHEN 1 THEN 'Shipped'
        WHEN 2 THEN 'Confirmed' WHEN 3 THEN 'Cancelled'
        ELSE 'Pending'
    END AS Status,
    CASE (n % 3)
        WHEN 0 THEN 'Online' WHEN 1 THEN 'Mobile App'
        ELSE 'Marketplace'
    END AS Channel
FROM CTE_Numbers;

PRINT CONCAT('Orders inserted: ', @@ROWCOUNT);
GO

-- ============================================================
-- STEP 5: Insert ~150,000 OrderItems (avg 3 items per order)
-- ============================================================
PRINT 'Inserting OrderItems (~150,000)...';

;WITH CTE_Items AS (
    SELECT TOP 150000 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.objects a CROSS JOIN sys.objects b CROSS JOIN sys.objects c
)
INSERT INTO dbo.OrderItems (OrderID, ProductID, Quantity, UnitPrice, Discount)
SELECT
    (n % 50000) + 1 AS OrderID,
    (n % 500) + 1 AS ProductID,
    (n % 5) + 1 AS Quantity,
    CAST(((n % 50) + 1) * 199.99 AS DECIMAL(10,2)) AS UnitPrice,
    CAST((n % 20) AS DECIMAL(5,2)) AS Discount
FROM CTE_Items;

PRINT CONCAT('OrderItems inserted: ', @@ROWCOUNT);
GO

-- ============================================================
-- STEP 6: Insert Payments
-- ============================================================
PRINT 'Inserting Payments...';

INSERT INTO dbo.Payments (OrderID, PaymentDate, Amount, Method, TransactionRef, Status)
SELECT
    o.OrderID,
    DATEADD(MINUTE, 30, o.OrderDate) AS PaymentDate,
    o.TotalAmount AS Amount,
    CASE (o.OrderID % 4)
        WHEN 0 THEN 'UPI'
        WHEN 1 THEN 'Credit Card'
        WHEN 2 THEN 'Net Banking'
        ELSE 'Debit Card'
    END AS Method,
    CONCAT('TXN', o.OrderID, RIGHT(CONVERT(VARCHAR, NEWID()), 8)) AS TransactionRef,
    CASE (o.OrderID % 20)
        WHEN 0 THEN 'Failed'
        WHEN 1 THEN 'Refunded'
        ELSE 'Success'
    END AS Status
FROM dbo.Orders o;

PRINT CONCAT('Payments inserted: ', @@ROWCOUNT);
GO

-- ============================================================
-- STEP 7: Insert Shipping for non-cancelled orders
-- ============================================================
PRINT 'Inserting Shipping records...';

INSERT INTO dbo.Shipping (OrderID, Carrier, TrackingNumber, ShippedDate, DeliveryDate, ShippingCost, Status)
SELECT
    o.OrderID,
    CASE (o.OrderID % 4)
        WHEN 0 THEN 'Blue Dart'
        WHEN 1 THEN 'Delhivery'
        WHEN 2 THEN 'Ekart'
        ELSE 'DTDC'
    END AS Carrier,
    CONCAT('TRACK', o.OrderID) AS TrackingNumber,
    DATEADD(DAY, 1, o.OrderDate) AS ShippedDate,
    DATEADD(DAY, 5, o.OrderDate) AS DeliveryDate,
    CAST((o.OrderID % 5 + 1) * 49.00 AS DECIMAL(8,2)) AS ShippingCost,
    o.Status AS Status
FROM dbo.Orders o
WHERE o.Status NOT IN ('Pending', 'Cancelled');

PRINT CONCAT('Shipping records inserted: ', @@ROWCOUNT);
GO

-- ============================================================
-- STEP 8: Final Summary
-- ============================================================
SELECT 'Customers'   AS TableName, COUNT(*) AS RowCount FROM dbo.Customers  UNION ALL
SELECT 'Products',                  COUNT(*)             FROM dbo.Products   UNION ALL
SELECT 'Inventory',                 COUNT(*)             FROM dbo.Inventory  UNION ALL
SELECT 'Orders',                    COUNT(*)             FROM dbo.Orders     UNION ALL
SELECT 'OrderItems',                COUNT(*)             FROM dbo.OrderItems UNION ALL
SELECT 'Payments',                  COUNT(*)             FROM dbo.Payments   UNION ALL
SELECT 'Shipping',                  COUNT(*)             FROM dbo.Shipping   UNION ALL
SELECT 'AuditLog',                  COUNT(*)             FROM dbo.AuditLog
ORDER BY TableName;

PRINT 'Data population complete!';
GO
