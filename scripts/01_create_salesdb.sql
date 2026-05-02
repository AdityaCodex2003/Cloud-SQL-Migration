-- ============================================================
-- Script: 01_create_salesdb.sql
-- Purpose: Create SalesDB schema for Azure SQL Migration project
-- Author: Aditya Kunwar
-- ============================================================

USE master;
GO

-- Drop and recreate the database
IF EXISTS (SELECT name FROM sys.databases WHERE name = 'SalesDB')
BEGIN
    ALTER DATABASE SalesDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SalesDB;
END
GO

CREATE DATABASE SalesDB
COLLATE SQL_Latin1_General_CP1_CI_AS;
GO

USE SalesDB;
GO

-- ============================================================
-- TABLE: Customers
-- ============================================================
CREATE TABLE dbo.Customers (
    CustomerID     INT IDENTITY(1,1) PRIMARY KEY,
    FullName       NVARCHAR(200) NOT NULL,
    Email          NVARCHAR(300) NOT NULL UNIQUE,
    Phone          NVARCHAR(20),
    City           NVARCHAR(100),
    State          NVARCHAR(100),
    Country        NVARCHAR(100) NOT NULL DEFAULT 'India',
    CreatedDate    DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    IsActive       BIT NOT NULL DEFAULT 1
);
GO

-- ============================================================
-- TABLE: Products
-- ============================================================
CREATE TABLE dbo.Products (
    ProductID      INT IDENTITY(1,1) PRIMARY KEY,
    ProductName    NVARCHAR(300) NOT NULL,
    Category       NVARCHAR(100) NOT NULL,
    SKU            NVARCHAR(50) NOT NULL UNIQUE,
    UnitPrice      DECIMAL(10,2) NOT NULL,
    CostPrice      DECIMAL(10,2) NOT NULL,
    IsActive       BIT NOT NULL DEFAULT 1,
    CreatedDate    DATETIME2 NOT NULL DEFAULT GETUTCDATE()
);
GO

-- ============================================================
-- TABLE: Inventory
-- ============================================================
CREATE TABLE dbo.Inventory (
    InventoryID    INT IDENTITY(1,1) PRIMARY KEY,
    ProductID      INT NOT NULL FOREIGN KEY REFERENCES dbo.Products(ProductID),
    WarehouseCode  NVARCHAR(20) NOT NULL,
    Quantity       INT NOT NULL DEFAULT 0,
    ReorderLevel   INT NOT NULL DEFAULT 50,
    LastUpdated    DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    CONSTRAINT UQ_Inventory_Product_Warehouse UNIQUE (ProductID, WarehouseCode)
);
GO

-- ============================================================
-- TABLE: Orders
-- ============================================================
CREATE TABLE dbo.Orders (
    OrderID        INT IDENTITY(1,1) PRIMARY KEY,
    CustomerID     INT NOT NULL FOREIGN KEY REFERENCES dbo.Customers(CustomerID),
    OrderDate      DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    TotalAmount    DECIMAL(12,2) NOT NULL,
    DiscountAmount DECIMAL(10,2) NOT NULL DEFAULT 0,
    TaxAmount      DECIMAL(10,2) NOT NULL DEFAULT 0,
    Status         NVARCHAR(30) NOT NULL DEFAULT 'Pending'
                   CHECK (Status IN ('Pending','Confirmed','Shipped','Delivered','Cancelled')),
    Channel        NVARCHAR(50) NOT NULL DEFAULT 'Online'
);
GO

CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID);
CREATE INDEX IX_Orders_OrderDate ON dbo.Orders (OrderDate);
CREATE INDEX IX_Orders_Status ON dbo.Orders (Status);
GO

-- ============================================================
-- TABLE: OrderItems
-- ============================================================
CREATE TABLE dbo.OrderItems (
    OrderItemID    INT IDENTITY(1,1) PRIMARY KEY,
    OrderID        INT NOT NULL FOREIGN KEY REFERENCES dbo.Orders(OrderID),
    ProductID      INT NOT NULL FOREIGN KEY REFERENCES dbo.Products(ProductID),
    Quantity       INT NOT NULL,
    UnitPrice      DECIMAL(10,2) NOT NULL,
    Discount       DECIMAL(5,2) NOT NULL DEFAULT 0,
    LineTotal      AS (Quantity * UnitPrice * (1 - Discount/100)) PERSISTED
);
GO

CREATE INDEX IX_OrderItems_OrderID ON dbo.OrderItems (OrderID);
CREATE INDEX IX_OrderItems_ProductID ON dbo.OrderItems (ProductID);
GO

-- ============================================================
-- TABLE: Payments
-- ============================================================
CREATE TABLE dbo.Payments (
    PaymentID      INT IDENTITY(1,1) PRIMARY KEY,
    OrderID        INT NOT NULL FOREIGN KEY REFERENCES dbo.Orders(OrderID),
    PaymentDate    DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    Amount         DECIMAL(12,2) NOT NULL,
    Method         NVARCHAR(50) NOT NULL,
    TransactionRef NVARCHAR(100),
    Status         NVARCHAR(20) NOT NULL DEFAULT 'Success'
                   CHECK (Status IN ('Success','Failed','Refunded','Pending'))
);
GO

-- ============================================================
-- TABLE: Shipping
-- ============================================================
CREATE TABLE dbo.Shipping (
    ShippingID     INT IDENTITY(1,1) PRIMARY KEY,
    OrderID        INT NOT NULL FOREIGN KEY REFERENCES dbo.Orders(OrderID),
    Carrier        NVARCHAR(100) NOT NULL,
    TrackingNumber NVARCHAR(100),
    ShippedDate    DATETIME2,
    DeliveryDate   DATETIME2,
    ShippingCost   DECIMAL(8,2) NOT NULL DEFAULT 0,
    Status         NVARCHAR(30) NOT NULL DEFAULT 'Processing'
);
GO

-- ============================================================
-- TABLE: AuditLog
-- ============================================================
CREATE TABLE dbo.AuditLog (
    LogID          INT IDENTITY(1,1) PRIMARY KEY,
    TableName      NVARCHAR(100) NOT NULL,
    Action         NVARCHAR(10) NOT NULL,
    RecordID       INT NOT NULL,
    ChangedBy      NVARCHAR(100) NOT NULL DEFAULT SYSTEM_USER,
    ChangedAt      DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    OldValues      NVARCHAR(MAX),
    NewValues      NVARCHAR(MAX)
);
GO

PRINT 'SalesDB schema created successfully.';
PRINT 'Tables: Customers, Products, Inventory, Orders, OrderItems, Payments, Shipping, AuditLog';
GO
