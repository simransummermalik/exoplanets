:- module(fpp_explanation, [
    explain_fpp/2,
    explain_fpp/3,
    evidence_ablation/2,
    evidence_ablation/3
]).

:- use_module(library(option)).
:- use_module(validate).
:- use_module('../population/generator').

/** <module> Leave-one-evidence-out explanation of target-specific FPP

Every recomputation reuses the baseline's final sample count and deterministic
seed set.  Differences therefore come from the evidence policy rather than a
different random population realization.
*/

explain_fpp(Target, Explanation) :-
    explain_fpp(Target, [], Explanation).

explain_fpp(Target, Options,
        fpp_explanation(
            target(Target), baseline_fpp(BaselineFPP),
            decomposition(Summaries), sensitivity(Ablations),
            dominant_suppressor(Dominant),
            convergence_failures(Failures), recommendation(Recommendation))) :-
    evidence_ablation(Target, Options,
        evidence_ablation(target(Target),
                          baseline(fpp(BaselineFPP), samples_per_seed(Count),
                                   independent_seeds(_), sampler(_)),
                          baseline_report(Report), results(Ablations))),
    report_summaries(Report, Summaries),
    dominant_ablation(Ablations, Dominant),
    convergence_failures(Count, Summaries, Failures),
    convergence_recommendation(Failures, Recommendation).

evidence_ablation(Target, Analysis) :-
    evidence_ablation(Target, [], Analysis).

evidence_ablation(Target, Options,
        evidence_ablation(target(Target),
                          baseline(fpp(BaselineFPP), samples_per_seed(Count),
                                   independent_seeds(Seeds), sampler(Sampler)),
                          baseline_report(BaselineReport), results(Results))) :-
    without_excluded_option(Options, BaselineOptions0),
    BaselineOptions = [excluded_evidence([])|BaselineOptions0],
    once(validate_target(Target, BaselineOptions, BaselineReport)),
    baseline_parameters(BaselineReport, BaselineFPP, Count, Seeds, Sampler),
    population_evidence_items(Items),
    maplist(ablate_item(Target, BaselineFPP, Count, Seeds, Sampler), Items, Results).

without_excluded_option(Options, Clean) :-
    exclude(is_excluded_option, Options, Clean).

is_excluded_option(excluded_evidence(_)).

baseline_parameters(
    validation_report(_, _, fpp(mean(FPP), _), _,
                      sampling(per_scenario_per_seed(Count),
                               independent_seeds(Seeds), _, sampler(Sampler)),
                      _, _, _, _, _), FPP, Count, Seeds, Sampler) :-
    number(FPP),
    !.
baseline_parameters(Report, _, _, _, _) :-
    throw(error(domain_error(explainable_validation_report, Report), _)).

ablate_item(Target, Baseline, Count, Seeds, Sampler,
        evidence_item(Evidence, Role, Dependency), Result) :-
    ablate_role(Role, Target, Evidence, Dependency,
                Baseline, Count, Seeds, Sampler, Result).

ablate_role(required, _, Evidence, Dependency, _, _, _, _,
        ablation(evidence(Evidence), role(required),
                 result(unresolved_model_collapse), change(unavailable),
                 diagnosis(required_for(Dependency)))) :-
    !.
ablate_role(unused, _, Evidence, Dependency, Baseline, _, _, _,
        ablation(evidence(Evidence), role(unused), result(fpp(Baseline)),
                 change(factor(1.0), orders_of_magnitude(0.0)),
                 diagnosis(not_consumed_by_population_validator(Dependency)))) :-
    !.
ablate_role(Role, Target, Evidence, Dependency, Baseline, Count, Seeds, Sampler,
        ablation(evidence(Evidence), role(Role), result(fpp(FPP)),
                 change(factor(Factor), orders_of_magnitude(Orders)),
                 diagnosis(recomputed_without(Dependency)))) :-
    AblationOptions = [
        seeds(Seeds), sample_schedule([Count]),
        fpp_tolerance(1.0e100), min_effective_samples(0.0),
        scenario_relative_tolerance(1.0e100),
        sampler(Sampler),
        excluded_evidence([Evidence])
    ],
    once(validate_target(Target, AblationOptions, Report)),
    report_fpp(Report, FPP),
    ratio_change(Baseline, FPP, Factor, Orders).

report_fpp(validation_report(_, _, fpp(mean(FPP), _), _, _, _, _, _, _, _), FPP) :-
    number(FPP).

ratio_change(Baseline, Ablated, Factor, Orders) :-
    (   Baseline > 0.0, Ablated > 0.0
    ->  Factor is Ablated / Baseline,
        Orders is log10(Factor)
    ;   Ablated =:= Baseline
    ->  Factor = 1.0,
        Orders = 0.0
    ;   Factor = unavailable,
        Orders = unavailable
    ).

report_summaries(
    validation_report(_, _, _, _, _, _, scenarios(Summaries), _, _, _),
    Summaries).

dominant_ablation(Ablations,
        evidence(Evidence, raises_fpp_by_orders(Orders), factor(Factor))) :-
    findall(Orders0-Evidence0-Factor0,
            ( member(ablation(evidence(Evidence0), _, result(fpp(_)),
                              change(factor(Factor0), orders_of_magnitude(Orders0)), _),
                     Ablations),
              number(Orders0)
            ), Ranked),
    keysort(Ranked, Sorted),
    reverse(Sorted, [Orders-Evidence-Factor|_]),
    !.
dominant_ablation(_, none_available).

convergence_failures(Count, Summaries, Failures) :-
    findall(Failure,
            ( member(Summary, Summaries),
              scenario_convergence_failure(Count, Summary, Failure)
            ), Failures).

scenario_convergence_failure(Count,
    scenario_summary(Scenario,
                     evidence(mean(Mean), interval(Minimum, Maximum)),
                     _, _, effective_samples_mean(ESS),
                     appropriate_fraction_mean(Appropriate),
                     importance_diagnostics(raw_weight_ess_mean(RawWeightESS),
                                            maximum_normalized_weight(MaxWeight), _),
                     _),
    convergence_failure(
        scenario(Scenario), effective_samples(ESS), target_effective_samples(200.0),
        seed_relative_range(RelativeRange), cause(Cause),
        estimated_draws_per_seed(Estimated))) :-
    evidence_relative_range(Mean, Minimum, Maximum, RelativeRange),
    (ESS < 200.0 -> true ; RelativeRange > 0.75),
    convergence_causes(Count, ESS, Appropriate, RelativeRange,
                       RawWeightESS, MaxWeight, Causes),
    Cause = diagnostics(Causes, raw_weight_ess(RawWeightESS),
                        maximum_normalized_weight(MaxWeight)),
    estimated_draws(Count, ESS, Estimated).

evidence_relative_range(Mean, Minimum, Maximum, Relative) :-
    (   abs(Mean) =< 1.0e-300
    ->  Relative = 0.0
    ;   Relative is (Maximum - Minimum) / abs(Mean)
    ).

convergence_causes(Count, ESS, Appropriate, Relative, RawWeightESS, MaxWeight,
                   Causes) :-
    findall(Cause,
            convergence_cause(Count, ESS, Appropriate, Relative,
                              RawWeightESS, MaxWeight, Cause), Causes).

convergence_cause(_, ESS, Appropriate, _, _, _,
                  followup_filter_rejects_all_draws) :-
    ESS =:= 0.0,
    Appropriate =:= 0.0.
convergence_cause(_, ESS, Appropriate, _, _, _, likelihood_weight_concentration) :-
    ESS < 200.0,
    \+ (ESS =:= 0.0, Appropriate =:= 0.0).
convergence_cause(_, _, _, Relative, _, _, independent_seed_disagreement) :-
    Relative > 0.75.
convergence_cause(Count, _, _, _, RawWeightESS, MaxWeight,
                  importance_weight_degeneracy) :-
    (RawWeightESS < 0.20 * Count ; MaxWeight > 0.05).

estimated_draws(_, ESS, unavailable) :-
    ESS =< 0.0,
    !.
estimated_draws(Count, ESS, Estimated) :-
    Estimated is ceiling(Count * 200.0 / ESS).

convergence_recommendation(Failures,
        [condition_on_eclipse_geometry,
         stratify_by_companion_and_depth_regime,
         importance_sample_observed_shape_neighborhood,
         retain_and_audit_importance_weights]) :-
    Failures \= [],
    !.
convergence_recommendation([], none_convergence_gates_passed).
