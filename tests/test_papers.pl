:- begin_tests(paper_lineage).

:- use_module('../src/exoproof').
:- use_module('../src/statistics/morton2012').
:- use_module('../src/quantities/intervals').

test(seager_solution_is_equation_and_assumption_addressed) :-
    paper_transit_solution(kepler_10_b,
        seager_solution(radius_ratio(_), flat_duration_hours(_),
                        impact_parameter(_), transit_scaled_semi_major_axis(_),
                        transit_stellar_density_solar(TransitDensity),
                        catalog_stellar_density_solar(CatalogDensity)),
        proof(citation(seager_mallen_ornelas_2003, equations(6, 7, 8, 9)),
              assumptions(Assumptions), evidence(EvidenceIds))),
    interval_intersection(TransitDensity, CatalogDensity, _),
    memberchk(circular_orbit, Assumptions),
    memberchk(k10_ingress_fixture, EvidenceIds).

test(citation_identifier_resolves_to_primary_source) :-
    literature_source(morton_2012, _, _, 2012,
                      '10.1088/0004-637X/761/1/6',
                      'https://arxiv.org/abs/1206.1568').

test(morton_background_planet_scenario_is_audited) :-
    audit_target(kepler_10_b,
                 audit(_, _, _, _, _, certificates(Certificates), _)),
    memberchk(certificate(background_transiting_planet, rejected, _, _, _, _),
              Certificates).

test(morton_eclipse_probability_equation_3) :-
    eclipse_probability(1.0, 0.1, 10.0, 0.0, 0.0, primary, Probability),
    assertion(abs(Probability - 0.11) < 1.0e-12).

test(morton_prior_is_product_of_three_named_factors) :-
    scenario_prior(0.05, 0.10, 0.20, Prior,
                   proof(citation(morton_2012, section('III.2')), _)),
    assertion(abs(Prior - 0.001) < 1.0e-12).

test(representative_population_score_is_inspectable) :-
    Instances = [
        instance(tp1, orbit(1.0, 0.1, 10.0, 0.0, 0.0, primary),
                 appropriate(true), shape(0.010, 2.0, 12.0)),
        instance(tp2, orbit(1.0, 0.1, 11.0, 0.0, 0.0, primary),
                 appropriate(true), shape(0.011, 2.1, 11.5)),
        instance(tp3, orbit(1.0, 0.1, 12.0, 0.0, 0.0, primary),
                 appropriate(false), shape(0.08, 5.0, 2.0))
    ],
    representative_population_score(
        transiting_planet, 1.0, Instances,
        observed_shape(shape(0.0105, 2.05, 11.8), sigma(0.001, 0.1, 0.5)),
        bandwidth(0.001, 0.1, 0.5),
        score(transiting_planet, prior(Prior), likelihood(Likelihood),
              contribution(Contribution)),
        proof(population_size(3), _, appropriate_fraction(Fraction), _, _)),
    Prior > 0.0,
    Likelihood > 0.0,
    Contribution > 0.0,
    assertion(abs(Fraction - 2.0/3.0) < 1.0e-12).

test(morton_kernel_consumes_explicit_importance_weights) :-
    Instances = [
        instance(a, orbit(1.0, 0.1, 10.0, 0.0, 0.0, primary),
                 appropriate(true), shape(0.010, 2.0, 12.0),
                 importance_weight(0.1)),
        instance(b, orbit(1.0, 0.1, 10.0, 0.0, 0.0, primary),
                 appropriate(true), shape(0.012, 2.2, 10.0),
                 importance_weight(0.9))
    ],
    representative_population_score(
        transiting_planet, 1.0, Instances,
        observed_shape(shape(0.011, 2.1, 11.0), sigma(0.001, 0.1, 0.5)),
        bandwidth(0.001, 0.1, 0.5), _,
        proof(_, _, _, _, likelihood(proof(_,
            approximation(_, importance_diagnostics(
                raw_weight_effective_sample_size(RawESS),
                maximum_normalized_weight(MaxWeight),
                weight_coefficient_of_variation(CV))), _,
            effective_sample_size(KernelESS), _)))),
    assertion(abs(RawESS - 1.0/0.82) < 1.0e-12),
    assertion(abs(MaxWeight - 0.9) < 1.0e-12),
    assertion(CV > 0.0),
    assertion(KernelESS > 0.0).

test(morton_specific_occurrence_fpp_equation) :-
    specific_occurrence_fpp(1000.0, 0.2, FPP),
    assertion(abs(FPP - 1.0/201.0) < 1.0e-12).

test(morton_score_aggregation_keeps_scenarios_separate) :-
    Scores = [
        score(transiting_planet, prior(1.0), likelihood(2.0), contribution(2.0)),
        score(target_eclipsing_binary, prior(0.1), likelihood(0.1),
              contribution(0.01)),
        score(background_eclipsing_binary, prior(0.1), likelihood(0.1),
              contribution(0.01))
    ],
    morton_fpp(Scores, 0.1, FPP, Factor, _),
    assertion(abs(Factor - 100.0) < 1.0e-12),
    assertion(abs(FPP - 1.0/11.0) < 1.0e-12).

test(validation_specific_occurrence_equation) :-
    validation_specific_occurrence(1000.0, 0.005, Required),
    assertion(abs(Required - 0.199) < 1.0e-12).

:- end_tests(paper_lineage).
