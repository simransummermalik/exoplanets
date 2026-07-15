:- initialization(main, main).

:- use_module('../src/exoproof').

main :-
    forall((available_target(Target, _, _), known_fault(Fault, _)),
           run_and_print(Target, Fault)),
    halt.

run_and_print(Target, Fault) :-
    run_fault(Target, Fault, Report),
    write_term(Report, [quoted(true), max_depth(0)]),
    write('.'),
    nl.

