:- initialization(main, main).

:- ensure_loaded(test_intervals).
:- ensure_loaded(test_solver).
:- ensure_loaded(test_evidence).
:- ensure_loaded(test_audit).
:- ensure_loaded(test_papers).
:- ensure_loaded(test_population).

main :-
    (   run_tests
    ->  halt(0)
    ;   halt(1)
    ).
