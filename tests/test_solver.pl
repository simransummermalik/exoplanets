:- begin_tests(branch_and_prune).

:- use_module('../src/solver/branch_and_prune').

test(square_contractor_narrows_radius_ratio) :-
    branch_and_prune(
        [k-interval(0.0, 1.0), depth-interval(0.039, 0.041)],
        [constraint(depth_relation, nonnegative_square(k, depth))],
        options(0.01, 8),
        result([solution(Box, converged, _)], [])),
    memberchk(k-interval(Low, High), Box),
    Low < 0.2,
    High > 0.2,
    High - Low =< 0.01.

test(local_unsat_core_names_constraint) :-
    branch_and_prune(
        [k-interval(0.0, 1.0), depth-interval(2.0, 3.0)],
        [constraint(depth_relation, nonnegative_square(k, depth))],
        options(0.01, 4),
        result([], [rejection(core(depth_relation, [k, depth], _), _)])).

test(product_contractor_propagates_backwards) :-
    contract_to_fixpoint(
        [a-interval(1.0, 10.0), b-interval(2.0, 2.0), c-interval(8.0, 8.0)],
        [constraint(product_relation, product(a, b, c))],
        consistent(Box, fixed_point), _),
    memberchk(a-interval(Low, High), Box),
    Low =< 4.0,
    High >= 4.0,
    High - Low < 1.0e-12.

:- end_tests(branch_and_prune).

