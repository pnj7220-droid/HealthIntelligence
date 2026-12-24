# Team indicators

Targets are starting proposals.

| Indicator | Calculation | Target |
|---|---|---|
| Delivered on time | Released by due date / all released | 90% |
| First-pass approval | Released without return to Draft / all released | 80% |
| Estimate accuracy | Hours spent / hours estimated | 80% to 120% |
| Balanced load | Staff between 50% and 85% load | 80% of staff |
| Quality rules within threshold | Rules not in breach / all rules | 95% |
| Correction rate | Releases corrected later / all released | Below 2% |

```sql
SELECT COUNT(*) AS Released,
       100.0 * SUM(CASE WHEN DeliveryStatus = 'Released on time' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS OnTimePct
FROM ops.vw_WorkQueue
WHERE WorkStage = 'Released';
```

Read these as signals about the system. A late product more often means unclear scope than low effort.
