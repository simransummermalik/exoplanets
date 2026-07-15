:- begin_tests(audit).

:- use_module('../src/exoproof').

test(confirmed_planet_is_admissible_with_open_alternative) :-
    audit_target(kepler_10_b,
        audit(_, _, disposition(planet_admissible_alternatives_open),
              reference(confirmed_planet), _, certificates(Certificates), _)),
    memberchk(certificate(transiting_planet, admissible, _, _, _, _), Certificates),
    memberchk(certificate(target_eclipsing_binary, rejected, _, _, _, _), Certificates),
    memberchk(certificate(hierarchical_eclipsing_binary, unresolved, _, _, _, _),
              Certificates),
    memberchk(certificate(background_eclipsing_binary, rejected, _, _, _, _),
              Certificates).

test(synthetic_binary_reproduces_false_positive_label) :-
    audit_target(synthetic_eb_1,
        audit(_, _, disposition(false_positive_supported),
              reference(false_positive), _, certificates(Certificates), _)),
    memberchk(certificate(transiting_planet, rejected, _, _, _, _), Certificates),
    memberchk(certificate(target_eclipsing_binary, admissible, _, _, _, _), Certificates).

test(ambiguous_candidate_remains_unresolved) :-
    audit_target(ambiguous_1,
        audit(_, _, disposition(unresolved),
              reference(intentionally_unresolved), _, _, _)).

test(rejection_explanation_is_evidence_addressed) :-
    explain_rejection(kepler_10_b, background_eclipsing_binary,
                      core(centroid_motion_exceeds_limit, EvidenceIds, _)),
    memberchk(k10_centroid_fixture, EvidenceIds),
    memberchk(k10_depth, EvidenceIds).

test(counterfactual_repair_uses_boundary) :-
    minimum_repair(kepler_10_b, background_eclipsing_binary,
                   change(centroid_shift_limit, at_least(Value), arcsec)),
    Value > 0.0009.

test(valid_solution_contains_only_derived_bounded_parameters) :-
    valid_planetary_solution(kepler_10_b,
        orbit(period(interval(_, _)), radius_earth(interval(_, _)),
              semi_major_axis_au(interval(_, _))),
        proof(Support)),
    memberchk(radius_is_planet_sized, Support).

test(fault_campaign_reports_first_changed_deduction) :-
    run_fault(kepler_10_b, depth_percent_as_fraction,
              fault_report(_, _, _, _, first_divergence(before(_), after(_)))).

:- end_tests(audit).

