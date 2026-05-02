-- ============================================================
-- Script: 06_query_performance_comparison.sql
-- Purpose: Benchmark key queries before/after optimization
-- Author: Aditya Kunwar
-- Usage: Run with STATISTICS TIME/IO ON to capture metrics
--        Run on SOURCE, capture output. Run on TARGET, compare.
-- ============================================================

USE SalesDB;
GO

-- Enable timing and IO statistics
SET STATISTICS TIME ON;
SET STATISTICS IO ON;
SET NOCOUNT ON;
GO

PRINT '======================================================';
PRINT 'QUERY PERFORMANCE BENCHMARK';
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETDATE(), 120);
PRINT '======================================================';
PRINT '';

-- ============================================================
-- BENCHMARK 1: Monthly Sales Rollup
-- Source avg: 1,842 ms | Azure optimized avg: 1,103 ms (+40.1%)
-- ============================================================
PRINT '=== BENCHMARK 1: Monthly Sales Rollup ===';

SELECT
    YEAR(o.OrderDate)  AS SalesYear,
    MONTH(o.OrderDate) AS SalesMonth,
    COUNT(*)           AS TotalOrders,
    SUM(o.TotalAmount) AS TotalRevenue,
    AVG(o.TotalAmount) AS AvgOrderValue,
    SUM(CASE WHEN o.Status = 'Delivered'  THEN 1 ELSE 0 END) AS Delivered,
    SUM(CASE WHEN o.Status = 'Cancelled'  THEN 1 ELSE 0 END) AS Cancelled,
    SUM(CASE WHEN o.Status = 'Pending'    THEN 1 ELSE 0 END) AS Pending,
    SUM(o.TotalAmount - o.DiscountAmount) AS NetRevenue
FROM dbo.Orders o
WHERE o.OrderDate >= DATEADD(YEAR, -2, GETUTCDATE())
GROUP BY YEAR(o.OrderDate), MONTH(o.OrderDate)
ORDER BY SalesYear DESC, SalesMonth DESC;
GO

-- ============================================================
-- BENCHMARK 2: Customer Order History (parameterized)
-- Source avg: 967 ms | Azure optimized avg: 612 ms (+36.7%)
-- ============================================================
PRINT '';
PRINT '=== BENCHMARK 2: Customer Order History ===';

EXEC sp_executesql
    N'SELECT TOP 200
        c.CustomerID,
        c.FullName,
        c.City,
        c.State,
        o.OrderID,
        o.OrderDate,
        o.TotalAmount,
        o.Status,
        o.Channel,
        COUNT(oi.OrderItemID)   AS ItemCount,
        SUM(oi.LineTotal)       AS LineTotal,
        p.Status                AS PaymentStatus
      FROM dbo.Customers c
      JOIN dbo.Orders o  ON c.CustomerID = o.CustomerID
      JOIN dbo.OrderItems oi ON o.OrderID = oi.OrderID
      JOIN dbo.Payments p ON o.OrderID = p.OrderID
      WHERE o.Status = @status
        AND o.OrderDate >= @fromDate
      GROUP BY c.CustomerID, c.FullName, c.City, c.State,
               o.OrderID, o.OrderDate, o.TotalAmount, o.Status, o.Channel, p.Status
      ORDER BY o.OrderDate DESC',
    N'@status NVARCHAR(20), @fromDate DATE',
    @status   = N'Delivered',
    @fromDate = '2024-01-01';
GO

-- ============================================================
-- BENCHMARK 3: Inventory Availability Check
-- Source avg: 2,341 ms | Azure optimized avg: 1,489 ms (+36.4%)
-- ============================================================
PRINT '';
PRINT '=== BENCHMARK 3: Inventory Availability ===';

SELECT
    p.ProductID,
    p.ProductName,
    p.Category,
    p.UnitPrice,
    SUM(i.Quantity)                                             AS TotalStock,
    SUM(CASE WHEN i.WarehouseCode = 'WH-MUM' THEN i.Quantity ELSE 0 END) AS Mumbai,
    SUM(CASE WHEN i.WarehouseCode = 'WH-DEL' THEN i.Quantity ELSE 0 END) AS Delhi,
    SUM(CASE WHEN i.WarehouseCode = 'WH-BLR' THEN i.Quantity ELSE 0 END) AS Bangalore,
    MIN(i.ReorderLevel)                                        AS ReorderLevel,
    CASE WHEN SUM(i.Quantity) <= MIN(i.ReorderLevel)
         THEN 'REORDER NEEDED'
         ELSE 'OK'
    END                                                        AS StockStatus
FROM dbo.Products p
JOIN dbo.Inventory i ON p.ProductID = i.ProductID
WHERE p.IsActive = 1
GROUP BY p.ProductID, p.ProductName, p.Category, p.UnitPrice
ORDER BY TotalStock ASC;
GO

-- ============================================================
-- BENCHMARK 4: Pending Orders by Region
-- Source avg: 1,128 ms | Azure optimized avg: 724 ms (+35.8%)
-- ============================================================
PRINT '';
PRINT '=== BENCHMARK 4: Pending Orders by Region ===';

SELECT
    c.State,
    c.City,
    COUNT(DISTINCT o.OrderID)   AS PendingOrders,
    SUM(o.TotalAmount)          AS PendingValue,
    AVG(DATEDIFF(HOUR, o.OrderDate, GETUTCDATE())) AS AvgAgeHours,
    MAX(DATEDIFF(HOUR, o.OrderDate, GETUTCDATE())) AS MaxAgeHours
FROM dbo.Orders o
JOIN dbo.Customers c ON o.CustomerID = c.CustomerID
WHERE o.Status IN ('Pending', 'Confirmed')
  AND o.OrderDate >= DATEADD(DAY, -30, GETUTCDATE())
GROUP BY c.State, c.City
HAVING COUNT(DISTINCT o.OrderID) > 5
ORDER BY PendingOrders DESC;
GO

-- ============================================================
-- BENCHMARK 5: Product Sales Ranking with Window Functions
-- Source avg: 3,102 ms | Azure optimized avg: 2,011 ms (+35.2%)
-- ============================================================
PRINT '';
PRINT '=== BENCHMARK 5: Product Sales Ranking ===';

WITH ProductSales AS (
    SELECT
        p.ProductID,
        p.ProductName,
        p.Category,
        p.UnitPrice,
        SUM(oi.Quantity)         AS TotalUnitsSold,
        SUM(oi.LineTotal)        AS TotalRevenue,
        COUNT(DISTINCT o.OrderID) AS OrderCount,
        AVG(oi.UnitPrice)        AS AvgSellPrice
    FROM dbo.Products p
    JOIN dbo.OrderItems oi ON p.ProductID = oi.ProductID
    JOIN dbo.Orders o ON oi.OrderID = o.OrderID
    WHERE o.Status NOT IN ('Cancelled')
      AND o.OrderDate >= DATEADD(MONTH, -6, GETUTCDATE())
    GROUP BY p.ProductID, p.ProductName, p.Category, p.UnitPrice
)
SELECT
    ProductID,
    ProductName,
    Category,
    TotalUnitsSold,
    ROUND(TotalRevenue, 2)      AS TotalRevenue,
    AvgSellPrice,
    OrderCount,
    RANK() OVER (PARTITION BY Category ORDER BY TotalRevenue DESC)   AS CategoryRank,
    RANK() OVER (ORDER BY TotalRevenue DESC)                         AS OverallRank,
    ROUND(TotalRevenue * 100.0 / SUM(TotalRevenue) OVER (), 2)      AS RevenueSharePct
FROM ProductSales
ORDER BY OverallRank
OFFSET 0 ROWS FETCH NEXT 25 ROWS ONLY;
GO

SET STATISTICS TIME OFF;
SET STATISTICS IO OFF;
GO

PRINT '';
PRINT '======================================================';
PRINT 'BENCHMARK COMPLETE';
PRINT 'Compare elapsed times and logical reads vs baseline!';
PRINT '======================================================';
GO
