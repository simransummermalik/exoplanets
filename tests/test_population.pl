:- begin_tests(target_population_validation).

:- use_module('../src/population/mist').
:- use_module('../src/population/trilegal').
:- use_module('../src/population/generator').
:- use_module('../src/validation/validate').
:- use_module('../src/validation/explain_fpp').
:- use_module('../src/validation/sampling_compare').

test(pinned_mist_grid_is_hashed_and_physical) :-
    mist_population_metadata(kepler_10_b,
        mist(_, _, _, _, _, _,
             sha256(bdd8973a14106ad18b5fd5b7f966d647bf2ec0f3a3fd76ec91b577d4361d1f40))),
    mist_star(kepler_10_b, 0.5,
              star(mass_solar(Mass), radius_solar(Radius),
                   teff_kelvin(Teff), _, _)),
    assertion(Mass > 0.45),
    assertion(Mass < 0.55),
    assertion(Radius > 0.0),
    assertion(Teff > 3000.0).

test(pinned_trilegal_field_is_hashed_and_nonempty) :-
    trilegal_population_metadata(kepler_10_b,
        trilegal(_, _, _, _, _, _,
                 sha256(cb43bff63f348e197e576b70078eaeee509e075753cce3043693c221d01d20da))),
    trilegal_star_count(kepler_10_b, Count),
    assertion(Count == 73).

test(population_draws_are_deterministic_and_addressable) :-
    generated_population(kepler_10_b, background_eclipsing_binary, 4, 101, A),
    generated_population(kepler_10_b, background_eclipsing_binary, 4, 101, B),
    assertion(A == B),
    morton_population(A, Morton),
    memberchk(instance(draw(background_eclipsing_binary, 101, 1), _, _, _,
                       importance_weight(1.0)), Morton).

test(all_five_morton_scenarios_generate) :-
    scenario_names(Scenarios),
    forall(member(Scenario, Scenarios),
           ( generated_population(kepler_10_b, Scenario, 3, 307, Rich),
             length(Rich, 3),
             morton_population(Rich, Morton),
             length(Morton, 3),
             scenario_existence_probability(kepler_10_b, Scenario, Probability),
             assertion(Probability >= 0.0),
             assertion(Probability =< 1.0)
           )).

test(evidence_policy_replays_same_draws_and_only_changes_filtering) :-
    generated_population(kepler_10_b, background_eclipsing_binary, 30, 101,
                         evidence_policy(exclude([])), Baseline),
    generated_population(kepler_10_b, background_eclipsing_binary, 30, 101,
                         evidence_policy(exclude([centroid_shift_limit])), Ablated),
    maplist(strip_appropriateness, Baseline, BaselinePhysics),
    maplist(strip_appropriateness, Ablated, AblatedPhysics),
    assertion(BaselinePhysics == AblatedPhysics),
    include(rich_appropriate, Baseline, BaselineAccepted),
    include(rich_appropriate, Ablated, AblatedAccepted),
    length(BaselineAccepted, BaselineCount),
    length(AblatedAccepted, AblatedCount),
    assertion(AblatedCount >= BaselineCount).

test(stratified_population_carries_positive_nonuniform_weights) :-
    generated_population(kepler_10_b, background_transiting_planet, 30, 101,
                         evidence_policy(exclude([])), stratified_importance, Rich),
    morton_population(Rich, Morton),
    findall(Weight,
            member(instance(_, _, _, _, importance_weight(Weight)), Morton),
            Weights),
    maplist(positive_weight, Weights),
    sort(Weights, UniqueWeights),
    length(UniqueWeights, UniqueCount),
    assertion(UniqueCount > 1).

test(importance_weights_recover_target_normalization) :-
    generated_population(kepler_10_b, background_transiting_planet, 300, 101,
                         evidence_policy(exclude([])), stratified_importance, Rich),
    findall(Weight,
            member(instance(_, _, _, _, _, _, _, _, _, prior_weight(Weight), _),
                   Rich),
            Weights),
    sum_list(Weights, Sum),
    Mean is Sum / 300.0,
    assertion(abs(Mean - 1.0) < 0.10).

test(validation_is_adaptive_but_model_boundary_remains_unresolved) :-
    Options = [seeds([101, 211]), sample_schedule([10, 20]),
               fpp_tolerance(1.0), min_effective_samples(0.0),
               scenario_relative_tolerance(0.0)],
    once(validate_target(kepler_10_b, Options, Report)),
    Report = validation_report(
        target(kepler_10_b), status(unresolved_model_boundary),
        fpp(mean(FPP), interval(_, _)), _,
        sampling(per_scenario_per_seed(20), independent_seeds([101, 211]),
                 adaptive_schedule([10, 20]), sampler(naive)),
        convergence_diagnostics(converged(false), _, _, _, _, _, _),
        scenarios(Summaries), _, _, model_boundaries(Boundaries)),
    number(FPP),
    length(Summaries, 5),
    memberchk(synthetic_ingress_secondary_centroid_evidence, Boundaries),
    memberchk(scenario_summary(transiting_planet, _, _, _, _, _, _,
                               population_reference(generator(exoproof_population_v2),
                                                    sampler(naive),
                                                    seeds([101, 211]),
                                                    samples_per_seed(20))),
              Summaries).

test(unsupported_target_is_unresolved_not_validated) :-
    validate_target(wasp_12_b,
        validation_report(target(wasp_12_b), status(unresolved_unsupported_target),
                          reason(no_pinned_population_inputs), _, _, _, _)).

test(fpp_explanation_reports_ablation_and_convergence_causes) :-
    Options = [seeds([101, 211]), sample_schedule([20]),
               fpp_tolerance(1.0), min_effective_samples(0.0),
               scenario_relative_tolerance(10.0)],
    once(explain_fpp(kepler_10_b, Options, Explanation)),
    Explanation = fpp_explanation(
        target(kepler_10_b), baseline_fpp(Baseline), decomposition(Summaries),
        sensitivity(Ablations), dominant_suppressor(_),
        convergence_failures(Failures), recommendation(_)),
    number(Baseline),
    length(Summaries, 5),
    memberchk(ablation(evidence(transit_depth), role(required),
                       result(unresolved_model_collapse), _, _), Ablations),
    memberchk(ablation(evidence(odd_even_significance), role(unused),
                       result(fpp(Baseline)), _, _), Ablations),
    Failures \= [],
    findall(Scenario,
            member(convergence_failure(scenario(Scenario), _, _, _, _, _), Failures),
            FailureScenarios),
    sort(FailureScenarios, UniqueScenarios),
    length(FailureScenarios, FailureCount),
    length(UniqueScenarios, FailureCount).

test(naive_sampler_remains_independent_comparison_baseline) :-
    Options = [seeds([101, 211]), sample_schedule([30]),
               fpp_tolerance(1.0), min_effective_samples(0.0),
               scenario_relative_tolerance(10.0),
               max_normalized_weight_share(1.0), min_raw_weight_fraction(0.0)],
    once(compare_samplers(kepler_10_b, Options, Comparison)),
    Comparison = sampling_comparison(
        target(kepler_10_b),
        fpp(naive(NaiveFPP), stratified_importance(WeightedFPP), ratio(Ratio)),
        status(naive(unresolved_model_boundary),
               stratified_importance(unresolved_model_boundary)),
        scenarios(Scenarios), _),
    maplist(number, [NaiveFPP, WeightedFPP, Ratio]),
    length(Scenarios, 5).

strip_appropriateness(
    instance(A, B, C, D, E, F, G, H, _Appropriate, I, J),
    instance(A, B, C, D, E, F, G, H, appropriate(redacted), I, J)).

rich_appropriate(instance(_, _, _, _, _, _, _, _, appropriate(true, _), _, _)).

positive_weight(Weight) :- Weight > 0.0.

:- end_tests(target_population_validation).
