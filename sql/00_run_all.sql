/*==============================================================================
  Health Intelligence 360  |  00_run_all.sql
  Purpose : Deploy everything from SQL Server Management Studio in one run.

  Before you press F5
    1. In SSMS choose Query > SQLCMD Mode. Lines starting with : turn grey.
    2. Edit the two paths below. Use folders the SQL SERVER SERVICE can read; a
       simple folder such as C:\HI360 works, your Desktop or Documents does not.
  Expected time: a few minutes. Files 10 and 14 each finish with "all ... checks passed".
==============================================================================*/
:setvar SqlPath  "C:\HI360\sql"
:setvar DataPath "C:\HI360\data\raw"
:on error exit

:r $(SqlPath)\01_create_database.sql
:r $(SqlPath)\02_schemas_and_tables.sql
:r $(SqlPath)\03_reference_data.sql
:r $(SqlPath)\04_staging_load.sql
:r $(SqlPath)\05_etl_procedures.sql
:r $(SqlPath)\06_reporting_views.sql
:r $(SqlPath)\07_ssrs_replacement.sql
:r $(SqlPath)\08_supervision_workflow.sql
:r $(SqlPath)\09_security.sql

USE HealthIntelligence360;
GO
EXEC etl.usp_LoadStaging @DataPath = N'$(DataPath)', @BatchFolder = N'batch_001';
EXEC etl.usp_RunBatch @BatchId = 1;
GO
EXEC etl.usp_LoadStaging @DataPath = N'$(DataPath)', @BatchFolder = N'batch_002';
EXEC etl.usp_RunBatch @BatchId = 2;
GO
:r $(SqlPath)\10_validation_tests.sql

/* Sexual Health and Wellness module. Remove this block to deploy the core only. */
:r $(SqlPath)\11_clinic_tables.sql
:r $(SqlPath)\12_clinic_load.sql
:r $(SqlPath)\13_clinic_reports.sql
USE HealthIntelligence360;
GO
EXEC etl.usp_LoadClinicStaging @DataPath = N'$(DataPath)', @BatchFolder = N'clinic_101';
EXEC etl.usp_RunClinicBatch @BatchId = 101;
GO
:r $(SqlPath)\14_clinic_validation_tests.sql
