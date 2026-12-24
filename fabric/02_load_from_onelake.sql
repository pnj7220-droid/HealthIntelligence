/*==============================================================================
  Health Intelligence 360  |  fabric/02_load_from_onelake.sql
  Target  : Microsoft Fabric Data Warehouse
  Status  : IMPLEMENTATION TEMPLATE. Not run in a Fabric tenant. The COPY INTO form
            follows Microsoft's published OneLake example.
  Before running: upload the CSV files in data/dashboard_ready/powerbi to the Files/hi360 folder
  of a lakehouse, then replace <workspace-id> and <lakehouse-id> everywhere.
  OneLake as a COPY INTO source was announced as a preview feature: confirm its
  current status for your tenant first.
  Each table is emptied and reloaded in full, so a rerun gives the same result.
==============================================================================*/
TRUNCATE TABLE hi.DimDate;
COPY INTO hi.DimDate FROM 'https://onelake.dfs.fabric.microsoft.com/<workspace-id>/<lakehouse-id>/Files/hi360/DimDate.csv'
WITH (FILE_TYPE = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',');
GO
TRUNCATE TABLE hi.DimGeography;
COPY INTO hi.DimGeography FROM 'https://onelake.dfs.fabric.microsoft.com/<workspace-id>/<lakehouse-id>/Files/hi360/DimGeography.csv'
WITH (FILE_TYPE = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',');
GO
TRUNCATE TABLE hi.DimFacility;
COPY INTO hi.DimFacility FROM 'https://onelake.dfs.fabric.microsoft.com/<workspace-id>/<lakehouse-id>/Files/hi360/DimFacility.csv'
WITH (FILE_TYPE = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',');
GO
TRUNCATE TABLE hi.DimCondition;
COPY INTO hi.DimCondition FROM 'https://onelake.dfs.fabric.microsoft.com/<workspace-id>/<lakehouse-id>/Files/hi360/DimCondition.csv'
WITH (FILE_TYPE = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',');
GO
TRUNCATE TABLE hi.FactEncounter;
COPY INTO hi.FactEncounter FROM 'https://onelake.dfs.fabric.microsoft.com/<workspace-id>/<lakehouse-id>/Files/hi360/FactEncounter.csv'
WITH (FILE_TYPE = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',');
GO
TRUNCATE TABLE hi.FactLaboratory;
COPY INTO hi.FactLaboratory FROM 'https://onelake.dfs.fabric.microsoft.com/<workspace-id>/<lakehouse-id>/Files/hi360/FactLaboratory.csv'
WITH (FILE_TYPE = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',');
GO
TRUNCATE TABLE hi.FactDiagnosis;
COPY INTO hi.FactDiagnosis FROM 'https://onelake.dfs.fabric.microsoft.com/<workspace-id>/<lakehouse-id>/Files/hi360/FactDiagnosis.csv'
WITH (FILE_TYPE = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',');
GO
TRUNCATE TABLE hi.FactReferral;
COPY INTO hi.FactReferral FROM 'https://onelake.dfs.fabric.microsoft.com/<workspace-id>/<lakehouse-id>/Files/hi360/FactReferral.csv'
WITH (FILE_TYPE = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',');
GO
TRUNCATE TABLE hi.FactPopulation;
COPY INTO hi.FactPopulation FROM 'https://onelake.dfs.fabric.microsoft.com/<workspace-id>/<lakehouse-id>/Files/hi360/FactPopulation.csv'
WITH (FILE_TYPE = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',');
GO
TRUNCATE TABLE hi.DataQuality;
COPY INTO hi.DataQuality FROM 'https://onelake.dfs.fabric.microsoft.com/<workspace-id>/<lakehouse-id>/Files/hi360/DataQuality.csv'
WITH (FILE_TYPE = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',');
GO
