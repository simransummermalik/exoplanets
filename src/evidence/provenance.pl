:- module(provenance, [
    provenance_record/2,
    evidence_ids/2,
    evidence_has_fixture/1
]).

:- use_module(evidence).

provenance_record(evidence(Id, Source, Original, Faults),
                  provenance{id:Id, source:Source, original:Original,
                             faults:Faults, source_record:SourceRecord}) :-
    evidence_source(Source, SourceRecord).

evidence_ids(Evidence, Ids) :-
    findall(Id,
            ( member(Item, Evidence),
              evidence_id(Item, Id)
            ),
            Raw),
    sort(Raw, Ids).

evidence_has_fixture(Evidence) :-
    member(evidence(_, Source, _, _), Evidence),
    evidence_source(Source, source(exoproof_fixture, _, _, _)),
    !.

evidence_id(evidence(Id, _, _, _), Id).
evidence_id(deduction(_, _, Sources), Id) :-
    member(evidence(Id, _, _, _), Sources).

