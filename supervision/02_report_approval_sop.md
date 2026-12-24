# Report approval procedure

`Draft > Peer review > Supervisor review > Approved > Released`

| Step | Who | Confirms |
|---|---|---|
| Draft to peer review | Author | Code runs, totals reconcile, limits are written |
| Peer review | Another analyst | Definitions, logic, denominators, small counts |
| Supervisor review | A supervisor who is not the author | Meaning, audience, risk, wording |
| Release | A supervisor | Version, date, contact and distribution list |

The database enforces this. For example:

```sql
EXEC ops.usp_AdvanceApproval @RequestId = 3, @ToStage = 'Approved', @ActorId = 1, @ReviewNote = N'Clear for release';
```

It refuses skipped steps, approval by a non-supervisor, authors reviewing their own work, and returning work without a note. Each move is kept in `ops.ApprovalHistory`.

In this demonstration the caller supplies `@ActorId`. Before real use, map it to the signed-in user so nobody can act as someone else.

**Urgent release:** peer and supervisor review may happen in one call with both present. Neither may be skipped.
