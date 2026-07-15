:- module(sampling_comparison, [
    compare_samplers/2,
    compare_samplers/3
]).

:- use_module(validate).

/** <module> Independent naïve versus weighted population-sampler comparison */

compare_samplers(Target, Comparison) :-
    compare_samplers(Target, [], Comparison).

compare_samplers(Target, Options,
        sampling_comparison(
            target(Target),
            fpp(naive(NaiveFPP), stratified_importance(WeightedFPP),
                ratio(WeightedToNaive)),
            status(naive(NaiveStatus), stratified_importance(WeightedStatus)),
            scenarios(ScenarioComparisons),
            reports(naive(NaiveReport), stratified_importance(WeightedReport)))) :-
    without_sampler_option(Options, Common0),
    comparison_defaults(Common0, Common),
    once(validate_target(Target, [sampler(naive)|Common], NaiveReport)),
    once(validate_target(Target, [sampler(stratified_importance)|Common],
                         WeightedReport)),
    report_core(NaiveReport, NaiveStatus, NaiveFPP, NaiveSummaries),
    report_core(WeightedReport, WeightedStatus, WeightedFPP, WeightedSummaries),
    safe_ratio(WeightedFPP, NaiveFPP, WeightedToNaive),
    maplist(compare_scenario(WeightedSummaries), NaiveSummaries,
            ScenarioComparisons).

without_sampler_option(Options, Clean) :-
    exclude(is_sampler_option, Options, Clean).

is_sampler_option(sampler(_)).

comparison_defaults(Options, Options) :-
    memberchk(sample_schedule(_), Options),
    !.
comparison_defaults(Options, [sample_schedule([2000])|Options]).

report_core(
    validation_report(_, status(Status), fpp(mean(FPP), _), _, _, _,
                      scenarios(Summaries), _, _, _),
    Status, FPP, Summaries).

compare_scenario(WeightedSummaries,
    scenario_summary(Scenario, evidence(mean(NaiveEvidence), _), _, _,
                     effective_samples_mean(NaiveESS), _,
                     importance_diagnostics(raw_weight_ess_mean(NaiveRawESS),
                                            maximum_normalized_weight(NaiveMaxWeight), _), _),
    scenario_sampling_comparison(
        Scenario,
        evidence(naive(NaiveEvidence), stratified_importance(WeightedEvidence),
                 ratio(EvidenceRatio)),
        kernel_ess(naive(NaiveESS), stratified_importance(WeightedESS),
                   ratio(ESSRatio)),
        raw_weight_ess(naive(NaiveRawESS), stratified_importance(WeightedRawESS)),
        maximum_normalized_weight(naive(NaiveMaxWeight),
                                  stratified_importance(WeightedMaxWeight)))) :-
    member(scenario_summary(Scenario, evidence(mean(WeightedEvidence), _), _, _,
                            effective_samples_mean(WeightedESS), _,
                            importance_diagnostics(
                                raw_weight_ess_mean(WeightedRawESS),
                                maximum_normalized_weight(WeightedMaxWeight), _), _),
           WeightedSummaries),
    safe_ratio(WeightedEvidence, NaiveEvidence, EvidenceRatio),
    safe_ratio(WeightedESS, NaiveESS, ESSRatio).

safe_ratio(Numerator, Denominator, Ratio) :-
    (   number(Numerator), number(Denominator), Denominator > 0.0
    ->  Ratio is Numerator / Denominator
    ;   Numerator =:= 0.0, Denominator =:= 0.0
    ->  Ratio = both_zero
    ;   Ratio = unavailable
    ).
