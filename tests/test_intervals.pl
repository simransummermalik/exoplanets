:- begin_tests(intervals).

:- use_module('../src/quantities/intervals').

test(multiplication_encloses_corner_extrema) :-
    interval_multiply(interval(-2.0, 3.0), interval(4.0, 5.0),
                      interval(Low, High)),
    Low =< -10.0,
    High >= 15.0.

test(division_encloses_result) :-
    interval_divide(interval(1.0, 2.0), interval(4.0, 5.0),
                    interval(Low, High)),
    Low =< 0.2,
    High >= 0.5.

test(division_by_interval_containing_zero, [fail]) :-
    interval_divide(interval(1.0, 2.0), interval(-1.0, 1.0), _).

test(square_root_is_outward_rounded) :-
    interval_sqrt(interval(4.0, 9.0), interval(Low, High)),
    Low =< 2.0,
    High >= 3.0.

test(intersection_rejects_disjoint_intervals, [fail]) :-
    interval_intersection(interval(0.0, 1.0), interval(2.0, 3.0), _).

:- end_tests(intervals).

