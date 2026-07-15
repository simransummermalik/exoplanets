:- begin_tests(evidence).

:- use_module('../src/evidence/evidence').

test(percent_is_converted_to_fraction) :-
    once(measurement(kepler_10_b, transit_depth, interval(Low, High), fraction, _)),
    Low < 0.000191,
    High > 0.000192.

test(fault_is_visible_in_provenance) :-
    context(kepler_10_b, [stellar_radius_doubled], Context),
    once(measurement(Context, stellar_radius, interval(Low, High), solar_radii,
                     evidence(_, _, _, faults([stellar_radius_doubled])))),
    Low < 2.112,
    High > 2.148.

test(unknown_fault_rejected,
     [throws(error(domain_error(known_fault, unknown_fault), _))]) :-
    context(kepler_10_b, [unknown_fault], _).

:- end_tests(evidence).
