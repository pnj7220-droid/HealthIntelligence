/*==============================================================================
  Health Intelligence 360  |  01_create_database.sql
  Purpose : Create the HealthIntelligence360 database if it does not exist.
  Safe to rerun: yes. It never drops or overwrites an existing database.
  Requires: SQL Server 2019 or later, permission to create databases.
==============================================================================*/
USE master;
GO
IF CAST(SERVERPROPERTY('ProductMajorVersion') AS int) < 15
    THROW 50001, 'Health Intelligence 360 requires SQL Server 2019 (version 15) or later.', 1;
GO
IF DB_ID('HealthIntelligence360') IS NULL
    CREATE DATABASE HealthIntelligence360;
GO
/* SIMPLE recovery suits a rebuildable demonstration database.
   A production warehouse should use FULL recovery with log backups. */
ALTER DATABASE HealthIntelligence360 SET RECOVERY SIMPLE;
GO
ALTER DATABASE HealthIntelligence360 SET READ_COMMITTED_SNAPSHOT ON WITH ROLLBACK IMMEDIATE;
GO
PRINT '01 complete: database HealthIntelligence360 is ready.';
GO
