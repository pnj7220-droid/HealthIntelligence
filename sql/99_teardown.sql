/*==============================================================================
  Health Intelligence 360  |  99_teardown.sql
  WARNING : Permanently deletes the HealthIntelligence360 database.
  To prevent accidents this script stops unless you change @Confirm to 'DELETE'.
==============================================================================*/
USE master;
GO
DECLARE @Confirm varchar(10) = 'NO';
IF @Confirm <> 'DELETE'
    THROW 50099, 'Nothing was deleted. Set @Confirm to DELETE in this script to continue.', 1;
IF DB_ID('HealthIntelligence360') IS NOT NULL
BEGIN
    ALTER DATABASE HealthIntelligence360 SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE HealthIntelligence360;
END;
GO
