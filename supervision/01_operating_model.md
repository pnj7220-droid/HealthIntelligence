# Analytics unit operating model

## Intake and priorities

| Priority | Meaning | Target |
|---|---|---|
| 1 | Health threat, legal deadline or executive need | Start the same day |
| 2 | Planned program or performance work | Agreed due date |
| 3 | Improvement or exploration | Scheduled when capacity allows |

Each request needs a decision it will support, an owner, a due date and an hour estimate. Requests live in `ops.WorkRequest`.

## Weekly rhythm

| When | What | Source |
|---|---|---|
| Monday | Assign work and remove blockers | `ops.vw_WorkQueue` |
| Wednesday | Peer review and methods discussion | Items in Peer review |
| Friday | Quality breaches and late work | `rpt.vw_DataQualityScorecard` |
| Monthly | Capacity, coaching and priorities | `ops.vw_StaffCapacity` |

## Capacity

Project capacity is weekly hours times project share. Meetings, training and support are the rest. Above 85 percent load, move or defer work. Above 100 percent, the supervisor changes scope or dates with the requester.

## Developing staff

Pair each person with a reviewer, rotate the presenter, and keep one growth goal per person. Use the workload view to balance work, never to rank people.
