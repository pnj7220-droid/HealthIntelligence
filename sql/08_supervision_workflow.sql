/*==============================================================================
  Health Intelligence 360  |  08_supervision_workflow.sql
  Purpose : Manage the analytics unit: assignments, capacity, report approval and
            service levels. Staff rows are fictional roles, not people.
  Safe to rerun: yes.

  Approval path:  Draft > Peer review > Supervisor review > Approved > Released
  Reviewers can return work to Draft. The author can never review or approve their
  own product (separation of duties), and every move is kept in ops.ApprovalHistory.
==============================================================================*/
USE HealthIntelligence360;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
IF OBJECT_ID('ops.StaffMember', 'U') IS NULL
CREATE TABLE ops.StaffMember (
    StaffId         int IDENTITY(1,1) NOT NULL CONSTRAINT PK_StaffMember PRIMARY KEY,
    StaffCode       varchar(10)  NOT NULL CONSTRAINT UQ_StaffMember_Code UNIQUE,
    RoleTitle       varchar(80)  NOT NULL,
    IsSupervisor    bit          NOT NULL,
    WeeklyHours     decimal(4,1) NOT NULL CONSTRAINT CK_StaffMember_Hours CHECK (WeeklyHours > 0 AND WeeklyHours <= 60),
    ProjectSharePct decimal(5,2) NOT NULL CONSTRAINT CK_StaffMember_Share CHECK (ProjectSharePct > 0 AND ProjectSharePct <= 100),
    IsActive        bit          NOT NULL CONSTRAINT DF_StaffMember_IsActive DEFAULT (1)
);
GO
IF OBJECT_ID('ops.WorkRequest', 'U') IS NULL
CREATE TABLE ops.WorkRequest (
    RequestId      int IDENTITY(1,1) NOT NULL CONSTRAINT PK_WorkRequest PRIMARY KEY,
    RequestTitle   varchar(150) NOT NULL CONSTRAINT UQ_WorkRequest_Title UNIQUE,
    RequesterUnit  varchar(80)  NOT NULL,
    PriorityLevel  tinyint      NOT NULL CONSTRAINT CK_WorkRequest_Priority CHECK (PriorityLevel IN (1, 2, 3)),
    ReceivedDate   date         NOT NULL,
    DueDate        date         NOT NULL,
    EstimatedHours decimal(6,1) NOT NULL CONSTRAINT CK_WorkRequest_Hours CHECK (EstimatedHours > 0),
    HoursSpent     decimal(6,1) NOT NULL CONSTRAINT DF_WorkRequest_Spent DEFAULT (0),
    AuthorId       int          NOT NULL CONSTRAINT FK_WorkRequest_Author REFERENCES ops.StaffMember (StaffId),
    WorkStage      varchar(20)  NOT NULL CONSTRAINT DF_WorkRequest_Stage DEFAULT ('Draft')
        CONSTRAINT CK_WorkRequest_Stage CHECK (WorkStage IN ('Draft', 'Peer review', 'Supervisor review', 'Approved', 'Released')),
    ReleasedDate   date         NULL,
    CONSTRAINT CK_WorkRequest_Dates CHECK (DueDate >= ReceivedDate)
);
GO
IF OBJECT_ID('ops.ApprovalTransition', 'U') IS NULL
CREATE TABLE ops.ApprovalTransition (
    FromStage          varchar(20) NOT NULL,
    ToStage            varchar(20) NOT NULL,
    RequiresSupervisor bit         NOT NULL,
    AuthorMayAct       bit         NOT NULL,
    CONSTRAINT PK_ApprovalTransition PRIMARY KEY (FromStage, ToStage)
);
GO
IF OBJECT_ID('ops.ApprovalHistory', 'U') IS NULL
CREATE TABLE ops.ApprovalHistory (
    HistoryId  bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ApprovalHistory PRIMARY KEY,
    RequestId  int           NOT NULL CONSTRAINT FK_ApprovalHistory_Request REFERENCES ops.WorkRequest (RequestId),
    FromStage  varchar(20)   NOT NULL,
    ToStage    varchar(20)   NOT NULL,
    ActorId    int           NOT NULL CONSTRAINT FK_ApprovalHistory_Actor REFERENCES ops.StaffMember (StaffId),
    ReviewNote nvarchar(500) NULL,
    ActedAt    datetime2(3)  NOT NULL CONSTRAINT DF_ApprovalHistory_ActedAt DEFAULT (SYSUTCDATETIME())
);
GO
INSERT INTO ops.ApprovalTransition (FromStage, ToStage, RequiresSupervisor, AuthorMayAct)
SELECT v.FromStage, v.ToStage, v.RequiresSupervisor, v.AuthorMayAct
FROM (VALUES
    ('Draft', 'Peer review', 0, 1),
    ('Peer review', 'Supervisor review', 0, 0), ('Peer review', 'Draft', 0, 0),
    ('Supervisor review', 'Approved', 1, 0),    ('Supervisor review', 'Draft', 1, 0),
    ('Approved', 'Released', 1, 1)
) AS v (FromStage, ToStage, RequiresSupervisor, AuthorMayAct)
WHERE NOT EXISTS (SELECT 1 FROM ops.ApprovalTransition AS t WHERE t.FromStage = v.FromStage AND t.ToStage = v.ToStage);
GO
INSERT INTO ops.StaffMember (StaffCode, RoleTitle, IsSupervisor, WeeklyHours, ProjectSharePct)
SELECT v.StaffCode, v.RoleTitle, v.IsSupervisor, v.WeeklyHours, v.ProjectSharePct
FROM (VALUES
    ('S01', 'Health analysis supervisor', 1, 40.0, 30.0),
    ('S02', 'Senior epidemiologist',      1, 40.0, 60.0),
    ('S03', 'Data engineer',              0, 40.0, 75.0),
    ('S04', 'Biostatistician',            0, 40.0, 75.0),
    ('S05', 'Health data analyst',        0, 40.0, 80.0),
    ('S06', 'Health data analyst',        0, 20.0, 80.0)
) AS v (StaffCode, RoleTitle, IsSupervisor, WeeklyHours, ProjectSharePct)
WHERE NOT EXISTS (SELECT 1 FROM ops.StaffMember AS t WHERE t.StaffCode = v.StaffCode);
GO
INSERT INTO ops.WorkRequest (RequestTitle, RequesterUnit, PriorityLevel, ReceivedDate, DueDate, EstimatedHours, HoursSpent, AuthorId, WorkStage, ReleasedDate)
SELECT v.RequestTitle, v.RequesterUnit, v.PriorityLevel, CAST(v.ReceivedDate AS date), CAST(v.DueDate AS date),
       v.EstimatedHours, v.HoursSpent, s.StaffId, v.WorkStage, CAST(v.ReleasedDate AS date)
FROM (VALUES
    ('Quarterly linkage to care brief',        'Care coordination',  2, '20261005', '20261030', 24.0, 26.0, 'S05', 'Released',          '20261029'),
    ('Respiratory season situation report',    'Emergency response', 1, '20261102', '20261109', 16.0, 15.0, 'S02', 'Released',          '20261110'),
    ('Laboratory turnaround review',           'Laboratory',         2, '20261104', '20261204', 30.0, 22.0, 'S04', 'Supervisor review', NULL),
    ('Age standardized rate atlas',            'Executive office',   2, '20261109', '20261218', 48.0, 20.0, 'S04', 'Draft',             NULL),
    ('Staging load performance tuning',        'Information systems',3, '20261112', '20261222', 36.0, 10.0, 'S03', 'Draft',             NULL),
    ('Clinic wait time root cause analysis',   'Clinic operations',  1, '20261116', '20261130', 40.0, 34.0, 'S05', 'Peer review',       NULL),
    ('Race and ethnicity completeness plan',   'Health equity',      2, '20261118', '20261216', 20.0,  6.0, 'S06', 'Draft',             NULL),
    ('Report catalog migration, wave 1',       'Information systems',2, '20261119', '20270115', 60.0, 12.0, 'S03', 'Draft',             NULL)
) AS v (RequestTitle, RequesterUnit, PriorityLevel, ReceivedDate, DueDate, EstimatedHours, HoursSpent, StaffCode, WorkStage, ReleasedDate)
INNER JOIN ops.StaffMember AS s ON s.StaffCode = v.StaffCode
WHERE NOT EXISTS (SELECT 1 FROM ops.WorkRequest AS t WHERE t.RequestTitle = v.RequestTitle);
GO

/* Move a product to its next stage. Enforces the path, supervisor authority and
   separation of duties, and writes history in the same transaction. */
CREATE OR ALTER PROCEDURE ops.usp_AdvanceApproval
    @RequestId int, @ToStage varchar(20), @ActorId int, @ReviewNote nvarchar(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @FromStage varchar(20), @AuthorId int, @NeedsSupervisor bit, @AuthorMayAct bit, @IsSupervisor bit;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @FromStage = w.WorkStage, @AuthorId = w.AuthorId
        FROM ops.WorkRequest AS w WITH (UPDLOCK, HOLDLOCK)
        WHERE w.RequestId = @RequestId;
        IF @FromStage IS NULL
            THROW 50040, 'Work request not found.', 1;

        SELECT @IsSupervisor = s.IsSupervisor FROM ops.StaffMember AS s WHERE s.StaffId = @ActorId AND s.IsActive = 1;
        IF @IsSupervisor IS NULL
            THROW 50041, 'The acting staff member was not found or is inactive.', 1;

        SELECT @NeedsSupervisor = t.RequiresSupervisor, @AuthorMayAct = t.AuthorMayAct
        FROM ops.ApprovalTransition AS t
        WHERE t.FromStage = @FromStage AND t.ToStage = @ToStage;
        IF @NeedsSupervisor IS NULL
            THROW 50042, 'That stage change is not allowed. See ops.ApprovalTransition.', 1;
        IF @NeedsSupervisor = 1 AND @IsSupervisor = 0
            THROW 50043, 'This step requires a supervisor.', 1;
        IF @AuthorMayAct = 0 AND @ActorId = @AuthorId
            THROW 50044, 'Separation of duties: an author cannot review or approve their own product.', 1;
        IF @ToStage = 'Draft' AND NULLIF(TRIM(@ReviewNote), N'') IS NULL
            THROW 50045, 'A review note is required when work is returned.', 1;

        UPDATE ops.WorkRequest
        SET WorkStage = @ToStage,
            ReleasedDate = CASE WHEN @ToStage = 'Released' THEN CAST(SYSDATETIME() AS date) ELSE ReleasedDate END
        WHERE RequestId = @RequestId;

        INSERT INTO ops.ApprovalHistory (RequestId, FromStage, ToStage, ActorId, ReviewNote)
        VALUES (@RequestId, @FromStage, @ToStage, @ActorId, @ReviewNote);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

/* Remaining hours against four weeks of project capacity */
CREATE OR ALTER VIEW ops.vw_StaffCapacity AS
SELECT s.StaffCode, s.RoleTitle,
       CAST(s.WeeklyHours * s.ProjectSharePct / 100.0 * 4 AS decimal(7,1)) AS FourWeekCapacityHours,
       COALESCE(w.OpenProducts, 0) AS OpenProducts,
       CAST(COALESCE(w.RemainingHours, 0) AS decimal(7,1)) AS RemainingHours,
       CAST(100.0 * COALESCE(w.RemainingHours, 0) / (s.WeeklyHours * s.ProjectSharePct / 100.0 * 4) AS decimal(7,1)) AS LoadPct
FROM ops.StaffMember AS s
LEFT JOIN (
    SELECT r.AuthorId, COUNT(*) AS OpenProducts,
           SUM(CASE WHEN r.EstimatedHours > r.HoursSpent THEN r.EstimatedHours - r.HoursSpent ELSE 0 END) AS RemainingHours
    FROM ops.WorkRequest AS r
    WHERE r.WorkStage <> 'Released'
    GROUP BY r.AuthorId
) AS w ON w.AuthorId = s.StaffId
WHERE s.IsActive = 1;
GO
CREATE OR ALTER VIEW ops.vw_WorkQueue AS
SELECT w.RequestId, w.RequestTitle, w.RequesterUnit, w.PriorityLevel, w.WorkStage, s.StaffCode, s.RoleTitle,
       w.ReceivedDate, w.DueDate, w.ReleasedDate, w.EstimatedHours, w.HoursSpent,
       CASE WHEN w.WorkStage = 'Released' AND w.ReleasedDate <= w.DueDate THEN 'Released on time'
            WHEN w.WorkStage = 'Released' THEN 'Released late'
            WHEN w.DueDate < CAST(SYSDATETIME() AS date) THEN 'Overdue'
            WHEN w.DueDate <= DATEADD(DAY, 7, CAST(SYSDATETIME() AS date)) THEN 'Due within 7 days'
            ELSE 'On track' END AS DeliveryStatus
FROM ops.WorkRequest AS w
INNER JOIN ops.StaffMember AS s ON s.StaffId = w.AuthorId;
GO
PRINT '08 complete: supervision workflow is ready.';
GO
