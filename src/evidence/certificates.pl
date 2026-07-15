:- module(certificates, [
    hypothesis_certificate/3,
    supported_deductions/2,
    open_requirements/2
]).

:- use_module('../hypotheses/planet', []).
:- use_module('../hypotheses/target_eb', []).
:- use_module('../hypotheses/hierarchical_eb', []).
:- use_module('../hypotheses/background_eb', []).
:- use_module('../hypotheses/background_planet', []).
:- use_module('../solver/unsat_core').

hypothesis_certificate(Context, Hypothesis,
        certificate(Hypothesis, Status, proof(SupportIds), Core,
                    open(OpenDetails), findings(Findings))) :-
    hypothesis_findings(Hypothesis, Context, Findings),
    supported_deductions(Findings, SupportIds),
    open_requirements(Findings, OpenDetails),
    certificate_status(Hypothesis, Findings, Status, Core).

supported_deductions(Findings, Ids) :-
    findall(Id, member(finding(Id, support, _, _), Findings), Ids).

open_requirements(Findings, Details) :-
    findall(requirement(Id, Detail),
            member(finding(Id, open, Detail, _), Findings),
            Details).

hypothesis_findings(transiting_planet, Context, Findings) :-
    planet_hypothesis:constraints(Context, Findings).
hypothesis_findings(target_eclipsing_binary, Context, Findings) :-
    target_eb_hypothesis:constraints(Context, Findings).
hypothesis_findings(hierarchical_eclipsing_binary, Context, Findings) :-
    hierarchical_eb_hypothesis:constraints(Context, Findings).
hypothesis_findings(background_eclipsing_binary, Context, Findings) :-
    background_eb_hypothesis:constraints(Context, Findings).
hypothesis_findings(background_transiting_planet, Context, Findings) :-
    background_planet_hypothesis:constraints(Context, Findings).

certificate_status(_, Findings, rejected, Core) :-
    minimal_rejection_core(Findings, Core),
    !.
certificate_status(transiting_planet, Findings, admissible, none) :-
    \+ member(finding(_, open, _, _), Findings),
    member(finding(_, support, _, _), Findings),
    !.
certificate_status(target_eclipsing_binary, Findings, admissible, none) :-
    member(finding(_, support, _, _), Findings),
    !.
certificate_status(_, _, unresolved, none).
