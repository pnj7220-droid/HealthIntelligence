# Data quality escalation procedure

1. After each load, open `rpt.vw_DataQualityScorecard`.
2. For each breach, list the affected rows in `audit.DataQualityException`.
3. Assign the steward named on the rule.
4. Fix at the source, then reload the batch. Rerunning is safe.
5. Record the cause and prevention step.

| Level | Trigger | Owner | First response | Goal |
|---|---|---|---|---|
| 1 | One rule in breach, no published figure affected | Data steward | 1 working day | 5 working days |
| 2 | Breach repeats, or a published figure may change | Data governance lead | 4 working hours | 2 working days |
| 3 | Load failed, public health alert affected, or privacy concern | Supervisor | 1 hour | Same day plan |

Response times are proposals to agree with your team.

**Correcting a published figure:** withdraw it, state what changed and why, reissue with a version number, and notify everyone who received the original.

In this data, thresholds are tight and batch 2 is small, so ten breaches are expected.
