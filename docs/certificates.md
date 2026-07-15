# Certificate terms

The stable machine-facing output is a quoted Prolog term:

```text
certificate(
  Hypothesis,
  Status,
  proof(SupportingDeductionIds),
  CoreOrNone,
  open(Requirements),
  findings(AllFindings)
)
```

Statuses are `admissible`, `rejected`, or `unresolved`. A finding has the form
`finding(Id, Kind, Detail, EvidenceRecords)`, where `Kind` is `support`,
`contradiction`, or `open`. Evidence records retain the source ID, original
value and unit, and all injected faults.

`core(Id, EvidenceIds, Detail)` is the smallest declared rejection rule for the
hypothesis. It is a local modeled core, not yet a general minimal
unsatisfiable subset across an arbitrary nonlinear system.

Run `exoproof audit TARGET --term` for the complete audit term. Default console
output is a human rendering of the same structure.

