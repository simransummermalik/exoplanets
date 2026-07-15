:- module(unsat_core, [minimal_rejection_core/2]).

:- use_module('../evidence/provenance').

/** <module> Minimal modeled rejection cores

Each contradiction rule declares all observations used by that rule.  This
module selects a smallest declared contradiction.  It does not claim to be a
general minimal-unsatisfiable-subset solver for arbitrary nonlinear systems.
*/

minimal_rejection_core(Findings, core(Id, EvidenceIds, Detail)) :-
    findall(candidate(Count, Id0, EvidenceIds0, Detail0),
            ( member(finding(Id0, contradiction, Detail0, Evidence), Findings),
              evidence_ids(Evidence, EvidenceIds0),
              length(EvidenceIds0, Count)
            ),
            Candidates),
    Candidates \= [],
    sort(Candidates, [candidate(_, Id, EvidenceIds, Detail)|_]).

