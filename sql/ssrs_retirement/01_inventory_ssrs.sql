/*==============================================================================
  Health Intelligence 360  |  ssrs_retirement/01_inventory_ssrs.sql
  Purpose : Find out what an existing SSRS server holds before switching it off.
  Run it  : against your own ReportServer database, with read permission. Every
            statement is a SELECT. Nothing is changed.
  Note    : Microsoft documents the ExecutionLog3 view for querying. The Catalog and
            Subscriptions tables are internal, so their structure can change.
            If your catalog database has another name, change the USE line.
            Check whether you are allowed to export report definitions: they can
            contain server names and query text. Do not commit results to GitHub.
==============================================================================*/
USE ReportServer;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
/* A. Reports, owners, and use inside the execution log retention window (60 days by default, so older use may not appear) */
WITH RecentUse AS (
    SELECT l.ItemPath, COUNT(*) AS Runs, COUNT(DISTINCT l.UserName) AS DistinctUsers, MAX(l.TimeStart) AS LastRun,
           SUM(CASE WHEN l.Status <> 'rsSuccess' THEN 1 ELSE 0 END) AS FailedRuns,
           SUM(CASE WHEN l.RequestType = 'Subscription' THEN 1 ELSE 0 END) AS SubscriptionRuns
    FROM dbo.ExecutionLog3 AS l
    WHERE l.TimeStart >= DATEADD(DAY, -90, SYSDATETIME())
    GROUP BY l.ItemPath
)
SELECT c.Path AS ReportPath, c.Name AS ReportName, c.CreationDate, c.ModifiedDate,
       COALESCE(u.Runs, 0) AS Runs, COALESCE(u.DistinctUsers, 0) AS DistinctUsers, u.LastRun,
       COALESCE(u.FailedRuns, 0) AS FailedRuns, COALESCE(u.SubscriptionRuns, 0) AS SubscriptionRuns,
       CASE WHEN u.Runs IS NULL THEN 'Candidate to retire: confirm with the owner'
            WHEN u.SubscriptionRuns = u.Runs THEN 'Scheduled delivery: move to rpt.ReportSubscription'
            WHEN u.DistinctUsers >= 5 THEN 'Interactive: rebuild in Power BI or Tableau'
            ELSE 'Low use: report procedure plus export' END AS SuggestedPath
FROM dbo.Catalog AS c
LEFT JOIN RecentUse AS u ON u.ItemPath = c.Path
WHERE c.Type = 2
ORDER BY COALESCE(u.Runs, 0) DESC, c.Path;
GO
/* B. Active subscriptions that someone will miss */
SELECT c.Path AS ReportPath, s.Description, s.DeliveryExtension, s.LastStatus, s.LastRunTime, s.EventType
FROM dbo.Subscriptions AS s
INNER JOIN dbo.Catalog AS c ON c.ItemID = s.Report_OID
ORDER BY c.Path;
GO
/* C. The SQL behind each report, ready to be rewritten as a report procedure.
      local-name() makes the search independent of the RDL schema version. */
WITH Definitions AS (
    SELECT c.Path, TRY_CONVERT(xml, CONVERT(varbinary(max), c.Content)) AS Rdl
    FROM dbo.Catalog AS c
    WHERE c.Type = 2 AND c.Content IS NOT NULL
)
SELECT d.Path AS ReportPath,
       ds.n.value('@Name', 'nvarchar(200)') AS DatasetName,
       ds.n.value('(*[local-name()="Query"]/*[local-name()="CommandType"])[1]', 'nvarchar(50)') AS CommandType,
       ds.n.value('(*[local-name()="Query"]/*[local-name()="CommandText"])[1]', 'nvarchar(max)') AS CommandText
FROM Definitions AS d
CROSS APPLY d.Rdl.nodes('//*[local-name()="DataSet"]') AS ds (n)
ORDER BY d.Path, DatasetName;
GO
