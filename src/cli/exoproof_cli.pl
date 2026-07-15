:- module(exoproof_cli, [main/0]).

:- use_module('../exoproof').

:- initialization(main, main).

main :-
    current_prolog_flag(argv, Argv),
    catch(dispatch(Argv), Error, report_error(Error)).

dispatch([list]) :-
    !,
    forall(available_target(Target, Label, Kind),
           format('~w\t~w\t(~w)~n', [Target, Label, Kind])).
dispatch([audit, TargetAtom]) :-
    !,
    atom_target(TargetAtom, Target),
    audit_target(Target, Audit),
    print_audit(Audit).
dispatch([audit, TargetAtom, '--term']) :-
    !,
    atom_target(TargetAtom, Target),
    audit_target(Target, Audit),
    print_term(Audit).
dispatch([audit, TargetAtom, '--fault', FaultAtom]) :-
    !,
    atom_target(TargetAtom, Target),
    atom_target(FaultAtom, Fault),
    audit_target(Target, [Fault], Audit),
    print_audit(Audit).
dispatch([paper, TargetAtom]) :-
    !,
    atom_target(TargetAtom, Target),
    (   paper_transit_solution(Target, Solution, Proof)
    ->  print_term(paper_result(Target, Solution, Proof))
    ;   format('The paper equations cannot be evaluated for ~w with the available evidence.~n',
               [Target]),
        halt(2)
    ).
dispatch([validate, TargetAtom]) :-
    !,
    atom_target(TargetAtom, Target),
    validate_target_and_write(Target, Report, CertificatePath),
    print_validation(Report, CertificatePath).
dispatch([validate, TargetAtom, '--sampler', SamplerAtom]) :-
    !,
    atom_target(TargetAtom, Target),
    cli_sampler(SamplerAtom, Sampler),
    validate_target_and_write(Target, [sampler(Sampler)], Report, CertificatePath),
    print_validation(Report, CertificatePath).
dispatch(['explain-fpp', TargetAtom]) :-
    !,
    atom_target(TargetAtom, Target),
    explain_fpp(Target, Explanation),
    print_fpp_explanation(Explanation).
dispatch(['explain-fpp', TargetAtom, '--term']) :-
    !,
    atom_target(TargetAtom, Target),
    explain_fpp(Target, Explanation),
    print_term(Explanation).
dispatch(['explain-fpp', TargetAtom, '--sampler', SamplerAtom]) :-
    !,
    atom_target(TargetAtom, Target),
    cli_sampler(SamplerAtom, Sampler),
    explain_fpp(Target, [sampler(Sampler)], Explanation),
    print_fpp_explanation(Explanation).
dispatch(['evidence-ablation', TargetAtom]) :-
    !,
    atom_target(TargetAtom, Target),
    evidence_ablation(Target, Analysis),
    print_evidence_ablation(Analysis).
dispatch(['evidence-ablation', TargetAtom, '--term']) :-
    !,
    atom_target(TargetAtom, Target),
    evidence_ablation(Target, Analysis),
    print_term(Analysis).
dispatch(['sampling-compare', TargetAtom]) :-
    !,
    atom_target(TargetAtom, Target),
    compare_samplers(Target, Comparison),
    print_sampling_comparison(Comparison).
dispatch(['sampling-compare', TargetAtom, '--term']) :-
    !,
    atom_target(TargetAtom, Target),
    compare_samplers(Target, Comparison),
    print_term(Comparison).
dispatch([fpp, FactorAtom, RateAtom]) :-
    !,
    atom_number(FactorAtom, Factor),
    atom_number(RateAtom, Rate),
    fpp_from_evidence_factor(Factor, Rate, FPP),
    print_term(fpp(planet_evidence_factor(Factor),
                   specific_occurrence_rate(Rate), value(FPP))).
dispatch(['validation-rate', FactorAtom, FPPAtom]) :-
    !,
    atom_number(FactorAtom, Factor),
    atom_number(FPPAtom, TargetFPP),
    validation_occurrence_threshold(Factor, TargetFPP, Rate),
    print_term(required_specific_occurrence_rate(
                   planet_evidence_factor(Factor), target_fpp(TargetFPP),
                   value(Rate))).
dispatch([explain, TargetAtom, HypothesisAtom]) :-
    !,
    atom_target(TargetAtom, Target),
    atom_target(HypothesisAtom, Hypothesis),
    (   explain_rejection(Target, Hypothesis, Core)
    ->  print_term(Core)
    ;   format('Hypothesis ~w is not rejected for ~w.~n', [Hypothesis, Target]),
        halt(2)
    ).
dispatch([repair, TargetAtom, HypothesisAtom]) :-
    !,
    atom_target(TargetAtom, Target),
    atom_target(HypothesisAtom, Hypothesis),
    (   minimum_repair(Target, Hypothesis, Repair)
    ->  print_term(Repair)
    ;   format('No modeled repair: ~w is not rejected for ~w.~n',
               [Hypothesis, Target]),
        halt(2)
    ).
dispatch([fault, TargetAtom, FaultAtom]) :-
    !,
    atom_target(TargetAtom, Target),
    atom_target(FaultAtom, Fault),
    run_fault(Target, Fault, Report),
    print_term(Report).
dispatch([faults]) :-
    !,
    forall(known_fault(Fault, Description),
           format('~w\t~w~n', [Fault, Description])).
dispatch(_) :-
    usage,
    halt(1).

atom_target(Atom, Atom) :- atom(Atom), !.
atom_target(String, Atom) :- atom_string(Atom, String).

cli_sampler(naive, naive) :- !.
cli_sampler(stratified, stratified_importance) :- !.
cli_sampler(stratified_importance, stratified_importance) :- !.
cli_sampler(Sampler, _) :-
    throw(error(domain_error(population_sampler, Sampler), _)).

print_audit(audit(target(Target, Label), faults(Faults), disposition(Disposition),
                  reference(Reference), derived(Derived), certificates(Certificates),
                  warnings(Warnings))) :-
    format('EXOPROOF / TARGET AUDIT~n'),
    format('Target:      ~w (~w)~n', [Label, Target]),
    format('Disposition: ~w~n', [Disposition]),
    format('Reference:   ~w~n', [Reference]),
    format('Faults:      ~w~n~n', [Faults]),
    format('Derived intervals~n'),
    forall(member(derived(Name, interval(Low, High), Unit, _, _), Derived),
           format('  ~w: [~9g, ~9g] ~w~n', [Name, Low, High, Unit])),
    nl,
    format('Hypotheses~n'),
    forall(member(Certificate, Certificates), print_certificate(Certificate)),
    (   Warnings == []
    ->  true
    ;   nl, format('Warnings~n'),
        forall(member(Warning, Warnings), format('  - ~q~n', [Warning]))
    ).

print_certificate(certificate(Hypothesis, Status, proof(Support), Core,
                              open(Open), findings(_))) :-
    format('  ~w: ~w~n', [Hypothesis, Status]),
    (Support == [] -> true ; format('    proof: ~q~n', [Support])),
    (Core == none -> true ; format('    contradiction: ~q~n', [Core])),
    (Open == [] -> true ; format('    open: ~q~n', [Open])).

print_validation(
    validation_report(target(Target), status(Status),
                      fpp(mean(FPP), interval(Low, High)),
                      planet_evidence_factor(mean(Factor)),
                      sampling(per_scenario_per_seed(Count), independent_seeds(Seeds),
                               adaptive_schedule(Schedule), sampler(Sampler)),
                      convergence_diagnostics(converged(Converged), _,
                          maximum_fpp_deviation(Deviation),
                          minimum_seed_effective_samples(ESS),
                          minimum_scenario_effective_samples(MinScenarioESS),
                          importance_weight_gate(
                              minimum_raw_weight_ess(RawWeightESS),
                              maximum_normalized_weight(MaxWeightShare)),
                          scenario_seed_max_relative_deviation(ScenarioDeviation)),
                      scenarios(Summaries), _, _, model_boundaries(Boundaries)),
    CertificatePath) :-
    format('EXOPROOF / TARGET-SPECIFIC POPULATION VALIDATION~n'),
    format('Target: ~w~n~n', [Target]),
    format('SCENARIO EVIDENCE~n'),
    forall(member(scenario_summary(Scenario,
                  evidence(mean(Evidence), interval(EvidenceLow, EvidenceHigh)),
                  _, _, effective_samples_mean(ScenarioESS), _, _, _), Summaries),
           format('  ~w: ~6g  [~6g, ~6g]  ESS ~1f~n',
                  [Scenario, Evidence, EvidenceLow, EvidenceHigh, ScenarioESS])),
    format('~nFALSE POSITIVE PROBABILITY~n'),
    format('  FPP: ~8g~n', [FPP]),
    format('  seed interval: [~8g, ~8g]~n', [Low, High]),
    format('  planet evidence factor: ~8g~n', [Factor]),
    format('~nSTATUS~n  ~w~n', [Status]),
    format('  This is a research-preview FPP, not a statistical validation claim.~n'),
    format('~nCONVERGENCE~n'),
    format('  converged: ~w~n', [Converged]),
    format('  samples: ~d per scenario per seed~n', [Count]),
    format('  sampler: ~w~n', [Sampler]),
    format('  adaptive schedule: ~w~n', [Schedule]),
    format('  independent seeds: ~w~n', [Seeds]),
    format('  minimum seed ESS: ~1f~n', [ESS]),
    format('  minimum scenario ESS: ~1f~n', [MinScenarioESS]),
    format('  minimum raw-weight ESS: ~1f~n', [RawWeightESS]),
    format('  maximum normalized weight: ~6g~n', [MaxWeightShare]),
    format('  maximum FPP deviation: ~8g~n', [Deviation]),
    format('  scenario relative deviation: ~6g~n', [ScenarioDeviation]),
    format('~nMODEL BOUNDARIES~n'),
    forall(member(Boundary, Boundaries), format('  - ~w~n', [Boundary])),
    format('~nCERTIFICATE~n  ~w~n', [CertificatePath]).
print_validation(
    validation_report(target(Target), status(Status), reason(Reason), _, _, _, _),
    CertificatePath) :-
    format('EXOPROOF / TARGET-SPECIFIC POPULATION VALIDATION~n'),
    format('Target: ~w~nStatus: ~w~nReason: ~w~n', [Target, Status, Reason]),
    format('Certificate: ~w~n', [CertificatePath]).

print_fpp_explanation(
    fpp_explanation(target(Target), baseline_fpp(FPP),
                    decomposition(Summaries), sensitivity(Ablations),
                    dominant_suppressor(Dominant),
                    convergence_failures(Failures), recommendation(Recommendation))) :-
    format('EXOPROOF / FPP EXPLANATION~n'),
    format('Target: ~w~nBaseline FPP: ~8g~n~n', [Target, FPP]),
    format('FPP DECOMPOSITION~n'),
    format('  Scenario                         Prior       Likelihood   Evidence     ESS     Appropriate~n'),
    forall(member(scenario_summary(Scenario, evidence(mean(Evidence), _),
                                   prior_mean(Prior), likelihood_mean(Likelihood),
                                   effective_samples_mean(ESS),
                                   appropriate_fraction_mean(Appropriate), _, _), Summaries),
           format('  ~|~w~t~33+ ~9g  ~9g  ~9g  ~6g  ~6g~n',
                  [Scenario, Prior, Likelihood, Evidence, ESS, Appropriate])),
    format('~nDOMINANT SUPPRESSOR~n'),
    print_dominant_suppressor(Dominant),
    format('~nSENSITIVITY / LEAVE-ONE-EVIDENCE-OUT~n'),
    forall(member(Ablation, Ablations), print_ablation(Ablation)),
    format('~nCONVERGENCE FAILURE DIAGNOSTICS~n'),
    (   Failures == []
    ->  format('  all diagnostic gates passed~n')
    ;   forall(member(Failure, Failures), print_convergence_failure(Failure))
    ),
    format('~nRECOMMENDED SAMPLING ACTION~n  ~w~n', [Recommendation]),
    format('~nInterpretation: decomposition of an unresolved research-preview FPP.~n').

print_evidence_ablation(
    evidence_ablation(target(Target),
                      baseline(fpp(FPP), samples_per_seed(Count),
                               independent_seeds(Seeds), sampler(Sampler)),
                      _, results(Results))) :-
    format('EXOPROOF / EVIDENCE ABLATION~n'),
    format('Target: ~w~nBaseline FPP: ~8g~n', [Target, FPP]),
    format('Replay: ~d samples per scenario, seeds ~w, sampler ~w~n~n',
           [Count, Seeds, Sampler]),
    format('  Evidence                         Role        Result / change~n'),
    forall(member(Result, Results), print_ablation(Result)),
    format('~nAll recomputed rows replay identical seeded populations.~n').

print_dominant_suppressor(
    evidence(Evidence, raises_fpp_by_orders(Orders), factor(Factor))) :-
    format('  ~w~n  removing it multiplies FPP by ~6g (+~3f orders)~n',
           [Evidence, Factor, Orders]).
print_dominant_suppressor(none_available) :-
    format('  unavailable~n').

print_ablation(
    ablation(evidence(Evidence), role(Role), result(fpp(FPP)),
             change(factor(Factor), orders_of_magnitude(Orders)), diagnosis(Diagnosis))) :-
    !,
    format('  ~|~w~t~33+ ~|~w~t~12+ FPP ~9g; x~6g; +~3f orders; ~w~n',
           [Evidence, Role, FPP, Factor, Orders, Diagnosis]).
print_ablation(
    ablation(evidence(Evidence), role(Role), result(unresolved_model_collapse),
             change(unavailable), diagnosis(Diagnosis))) :-
    format('  ~|~w~t~33+ ~|~w~t~12+ unresolved model collapse; ~w~n',
           [Evidence, Role, Diagnosis]).

print_convergence_failure(
    convergence_failure(scenario(Scenario), effective_samples(ESS),
                        target_effective_samples(TargetESS),
                        seed_relative_range(Relative), cause(Cause),
                        estimated_draws_per_seed(Estimated))) :-
    format('  ~w: ESS ~2f / ~2f; seed relative range ~3f; cause ~w; ',
           [Scenario, ESS, TargetESS, Relative, Cause]),
    print_estimated_draws(Estimated).

print_estimated_draws(unavailable) :-
    format('estimated draws unavailable~n').
print_estimated_draws(Estimated) :-
    format('estimated draws/seed ~d~n', [Estimated]).

print_sampling_comparison(
    sampling_comparison(target(Target),
        fpp(naive(NaiveFPP), stratified_importance(WeightedFPP), ratio(FPPRatio)),
        status(naive(NaiveStatus), stratified_importance(WeightedStatus)),
        scenarios(Scenarios), _)) :-
    format('EXOPROOF / SAMPLER COMPARISON~n'),
    format('Target: ~w~n~n', [Target]),
    format('FPP~n  naive:                  ~9g~n', [NaiveFPP]),
    format('  stratified importance: ~9g~n', [WeightedFPP]),
    format('  weighted / naive:      '), print_ratio(FPPRatio),
    format('~nSTATUS~n  naive: ~w~n  stratified importance: ~w~n~n',
           [NaiveStatus, WeightedStatus]),
    format('SCENARIO COMPARISON~n'),
    forall(member(scenario_sampling_comparison(Scenario,
                  evidence(naive(NE), stratified_importance(WE), ratio(ER)),
                  kernel_ess(naive(NEss), stratified_importance(WEss), ratio(EssR)),
                  raw_weight_ess(naive(NRaw), stratified_importance(WRaw)),
                  maximum_normalized_weight(naive(NMax),
                                            stratified_importance(WMax))), Scenarios),
           ( format('  ~w~n', [Scenario]),
             format('    evidence: naive ~6g; weighted ~6g; ratio ', [NE, WE]),
             print_ratio(ER),
             format('    kernel ESS: ~2f -> ~2f; ratio ', [NEss, WEss]),
             print_ratio(EssR),
             format('    raw-weight ESS: ~2f -> ~2f; max weight: ~6g -> ~6g~n',
                    [NRaw, WRaw, NMax, WMax])
           )),
    format('~nThe naïve run remains an independent baseline; neither result can validate the target.~n').

print_ratio(Ratio) :-
    number(Ratio),
    !,
    format('~6g~n', [Ratio]).
print_ratio(Ratio) :-
    format('~w~n', [Ratio]).

print_term(Term) :-
    write_term(Term, [quoted(true), portray(true), max_depth(0)]),
    write('.'),
    nl.

report_error(Error) :-
    print_message(error, Error),
    halt(2).

usage :-
    format('Usage:\n'),
    format('  exoproof list\n'),
    format('  exoproof audit TARGET [--term | --fault FAULT]\n'),
    format('  exoproof paper TARGET\n'),
    format('  exoproof validate TARGET [--sampler naive|stratified]\n'),
    format('  exoproof explain-fpp TARGET [--term | --sampler naive|stratified]\n'),
    format('  exoproof evidence-ablation TARGET [--term]\n'),
    format('  exoproof sampling-compare TARGET [--term]\n'),
    format('  exoproof fpp PLANET_EVIDENCE_FACTOR SPECIFIC_OCCURRENCE_RATE\n'),
    format('  exoproof validation-rate PLANET_EVIDENCE_FACTOR TARGET_FPP\n'),
    format('  exoproof explain TARGET HYPOTHESIS\n'),
    format('  exoproof repair TARGET HYPOTHESIS\n'),
    format('  exoproof faults\n'),
    format('  exoproof fault TARGET FAULT\n').
