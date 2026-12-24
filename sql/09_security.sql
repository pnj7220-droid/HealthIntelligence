/*==============================================================================
  Health Intelligence 360  |  09_security.sql
  Purpose : Least privilege roles and row level security by facility.
  Safe to rerun: yes. Creates roles only; it creates no logins, users or passwords.

  Roles
    hi360_report_reader  run reports and read reporting views, only for facilities
                         granted in sec.FacilityAccess
    hi360_analyst        report reader rights plus the dw star schema, all facilities
    hi360_etl            load staging and run batches
    hi360_supervisor     analyst rights plus the ops workflow and audit evidence
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
IF DATABASE_PRINCIPAL_ID('hi360_report_reader') IS NULL CREATE ROLE hi360_report_reader AUTHORIZATION dbo;
IF DATABASE_PRINCIPAL_ID('hi360_analyst')       IS NULL CREATE ROLE hi360_analyst AUTHORIZATION dbo;
IF DATABASE_PRINCIPAL_ID('hi360_etl')           IS NULL CREATE ROLE hi360_etl AUTHORIZATION dbo;
IF DATABASE_PRINCIPAL_ID('hi360_supervisor')    IS NULL CREATE ROLE hi360_supervisor AUTHORIZATION dbo;
GO
GRANT SELECT, EXECUTE ON SCHEMA::rpt TO hi360_report_reader;
GRANT SELECT, EXECUTE ON SCHEMA::rpt TO hi360_analyst;
GRANT SELECT ON SCHEMA::dw  TO hi360_analyst;
GRANT SELECT ON SCHEMA::ref TO hi360_analyst;
GRANT SELECT, EXECUTE ON SCHEMA::rpt TO hi360_supervisor;
GRANT SELECT ON SCHEMA::dw    TO hi360_supervisor;
GRANT SELECT ON SCHEMA::audit TO hi360_supervisor;
GRANT SELECT ON SCHEMA::gov   TO hi360_supervisor;
GRANT SELECT, EXECUTE ON SCHEMA::ops TO hi360_supervisor;
GRANT EXECUTE ON SCHEMA::etl TO hi360_etl;
GRANT SELECT, INSERT, ALTER ON SCHEMA::stg TO hi360_etl;
GRANT SELECT ON SCHEMA::audit TO hi360_etl;
GO
IF OBJECT_ID('sec.FacilityAccess', 'U') IS NULL
CREATE TABLE sec.FacilityAccess (
    UserName    sysname NOT NULL,
    FacilityKey int     NOT NULL CONSTRAINT FK_FacilityAccess_Facility REFERENCES dw.DimFacility (FacilityKey),
    CONSTRAINT PK_FacilityAccess PRIMARY KEY (UserName, FacilityKey)
);
GO
/* The policy references the function, so the policy must be dropped before the
   function can be changed. This keeps the script safe to rerun. */
DROP SECURITY POLICY IF EXISTS sec.FacilityPolicy;
GO
CREATE OR ALTER FUNCTION sec.fn_FacilityFilter (@FacilityKey int)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS IsAllowed
    WHERE USER_NAME() = 'dbo'
       OR IS_ROLEMEMBER('db_owner') = 1
       OR IS_ROLEMEMBER('hi360_analyst') = 1
       OR IS_ROLEMEMBER('hi360_supervisor') = 1
       OR IS_ROLEMEMBER('hi360_etl') = 1
       OR EXISTS (SELECT 1 FROM sec.FacilityAccess AS a
                  WHERE a.UserName = USER_NAME() AND a.FacilityKey = @FacilityKey);
GO
CREATE SECURITY POLICY sec.FacilityPolicy
    ADD FILTER PREDICATE sec.fn_FacilityFilter(FacilityKey) ON dw.FactEncounter
    WITH (STATE = ON, SCHEMABINDING = ON);
GO
/* Laboratory, diagnosis, referral and treatment rows are only visible in the rpt
   views through an inner join to FactEncounter, so they inherit the same filter.
   Report readers have no direct access to the dw schema. */

/* Example, after creating a database user:
     ALTER ROLE hi360_report_reader ADD MEMBER [YourDomain\ClinicManager];
     INSERT INTO sec.FacilityAccess (UserName, FacilityKey)
     SELECT N'YourDomain\ClinicManager', FacilityKey FROM dw.DimFacility WHERE FacilityCode = 'F02';
*/
PRINT '09 complete: roles and row level security are active.';
GO
