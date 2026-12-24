/*==============================================================================
  Advanced query 05  |  Deduplication with a visible decision for every copy
  Question   : Which copy of a repeated encounter was kept, and why?
  Techniques : ROW_NUMBER with a deterministic tie break, COUNT OVER
  Run after  : sql/00_run_all.sql, or scripts 01 to 07 with both batches loaded
==============================================================================*/
USE HealthIntelligence360;
GO
WITH Ranked AS (
    SELECT s.EncounterCode, s.RecordSeq, s.ExtractedAt,
           ROW_NUMBER() OVER (PARTITION BY s.EncounterCode ORDER BY s.ExtractedAt DESC, s.RecordSeq DESC) AS CopyRank,
           COUNT(*)     OVER (PARTITION BY s.EncounterCode) AS Copies
    FROM stg.vw_Encounter AS s
    WHERE s.EncounterCode IS NOT NULL
)
SELECT r.EncounterCode, r.RecordSeq, r.ExtractedAt, r.Copies,
       CASE WHEN r.CopyRank = 1 THEN 'Kept: most recent extract' ELSE 'Quarantined: older copy' END AS Decision
FROM Ranked AS r
WHERE r.Copies > 1
ORDER BY r.EncounterCode, r.CopyRank;
GO
