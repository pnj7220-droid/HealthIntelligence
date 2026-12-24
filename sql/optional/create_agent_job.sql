/*==============================================================================
  Health Intelligence 360  |  optional/create_agent_job.sql
  Purpose : Nightly load at 02:30 through SQL Server Agent.
  Needs   : SQL Server Agent running (not available in Express edition), sysadmin or
            SQLAgentOperatorRole. Edit the two values marked EDIT first.
  Behavior: if the job already exists the script stops and changes nothing.
==============================================================================*/
USE msdb;
GO
IF EXISTS (SELECT 1 FROM dbo.sysjobs WHERE name = N'HI360 Nightly Load')
    THROW 50060, 'The job HI360 Nightly Load already exists. Delete it in SSMS first if you want to rebuild it.', 1;

DECLARE @DataPath nvarchar(400) = N'C:\HI360\data\raw';   -- EDIT: folder readable by the SQL Server service
DECLARE @BatchId  int = 2;                               -- EDIT: batch number to load
DECLARE @Command  nvarchar(max) =
      N'EXEC etl.usp_LoadStaging @DataPath = N''' + REPLACE(@DataPath, N'''', N'''''') + N''', @BatchFolder = N''batch_'
    + RIGHT(N'000' + CAST(@BatchId AS nvarchar(10)), 3) + N'''; '
    + N'EXEC etl.usp_RunBatch @BatchId = ' + CAST(@BatchId AS nvarchar(10)) + N';';

EXEC dbo.sp_add_job @job_name = N'HI360 Nightly Load', @enabled = 1,
     @description = N'Loads one Health Intelligence 360 batch. Failures are recorded in audit.AuditETL.';
EXEC dbo.sp_add_jobstep @job_name = N'HI360 Nightly Load', @step_name = N'Load staging and run batch', @subsystem = N'TSQL',
     @database_name = N'HealthIntelligence360', @command = @Command, @retry_attempts = 1, @retry_interval = 10;
EXEC dbo.sp_add_jobschedule @job_name = N'HI360 Nightly Load', @name = N'Nightly 0230', @freq_type = 4, @freq_interval = 1, @active_start_time = 23000;
EXEC dbo.sp_add_jobserver @job_name = N'HI360 Nightly Load', @server_name = N'(local)';
GO
