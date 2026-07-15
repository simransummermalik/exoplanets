:- module(contractors, [
    contract/4,
    box_interval/3,
    box_replace/4,
    valid_box/1
]).

:- use_module('../quantities/intervals').

/** <module> Small nonlinear interval contractors

Constraint specifications are intentionally data, so every contraction can be
logged and replayed.  Variables live in an ordered list Name-Interval.
*/

valid_box(Box) :-
    is_list(Box),
    forall(member(Name-Interval, Box),
           (atom(Name), interval_valid(Interval))).

box_interval(Box, Name, Interval) :-
    memberchk(Name-Interval, Box).

box_replace([Name-_|Rest], Name, Interval, [Name-Interval|Rest]) :-
    !.
box_replace([Pair|Rest], Name, Interval, [Pair|Updated]) :-
    box_replace(Rest, Name, Interval, Updated).

contract(constraint(Id, nonnegative_square(X, Y)), Box0, Outcome, Event) :-
    !,
    box_interval(Box0, X, X0),
    box_interval(Box0, Y, Y0),
    (   interval_intersection(X0, interval(0.0, 1.0Inf), XPositive),
        interval_power(XPositive, 2.0, YFromX),
        interval_intersection(Y0, YFromX, Y1),
        interval_sqrt(Y1, XFromY),
        interval_intersection(XPositive, XFromY, X1)
    ->  box_replace(Box0, X, X1, Box1),
        box_replace(Box1, Y, Y1, Box2),
        Outcome = consistent(Box2),
        Event = contraction(Id, nonnegative_square(X, Y),
                            before(X0, Y0), after(X1, Y1))
    ;   Outcome = inconsistent(core(Id, [X, Y],
                                    nonnegative_square(X0, Y0))),
        Event = contradiction(Id, nonnegative_square(X, Y), values(X0, Y0))
    ).
contract(constraint(Id, sum(A, B, C)), Box0, Outcome, Event) :-
    !,
    box_interval(Box0, A, A0),
    box_interval(Box0, B, B0),
    box_interval(Box0, C, C0),
    (   interval_add(A0, B0, CForward),
        interval_intersection(C0, CForward, C1),
        interval_subtract(C1, B0, ABackward),
        interval_intersection(A0, ABackward, A1),
        interval_subtract(C1, A1, BBackward),
        interval_intersection(B0, BBackward, B1)
    ->  replace_three(Box0, A, A1, B, B1, C, C1, Box1),
        Outcome = consistent(Box1),
        Event = contraction(Id, sum(A, B, C),
                            before(A0, B0, C0), after(A1, B1, C1))
    ;   Outcome = inconsistent(core(Id, [A, B, C], sum(A0, B0, C0))),
        Event = contradiction(Id, sum(A, B, C), values(A0, B0, C0))
    ).
contract(constraint(Id, product(A, B, C)), Box0, Outcome, Event) :-
    !,
    box_interval(Box0, A, A0),
    box_interval(Box0, B, B0),
    box_interval(Box0, C, C0),
    (   interval_multiply(A0, B0, CForward),
        interval_intersection(C0, CForward, C1),
        inverse_product(C1, B0, A0, A1),
        inverse_product(C1, A1, B0, B1)
    ->  replace_three(Box0, A, A1, B, B1, C, C1, Box1),
        Outcome = consistent(Box1),
        Event = contraction(Id, product(A, B, C),
                            before(A0, B0, C0), after(A1, B1, C1))
    ;   Outcome = inconsistent(core(Id, [A, B, C], product(A0, B0, C0))),
        Event = contradiction(Id, product(A, B, C), values(A0, B0, C0))
    ).
contract(constraint(Id, subset(Variable, Allowed)), Box0, Outcome, Event) :-
    !,
    box_interval(Box0, Variable, Before),
    (   interval_intersection(Before, Allowed, After)
    ->  box_replace(Box0, Variable, After, Box1),
        Outcome = consistent(Box1),
        Event = contraction(Id, subset(Variable, Allowed),
                            before(Before), after(After))
    ;   Outcome = inconsistent(core(Id, [Variable], subset(Before, Allowed))),
        Event = contradiction(Id, subset(Variable, Allowed), value(Before))
    ).
contract(Specification, _, _, _) :-
    throw(error(domain_error(interval_contractor, Specification), _)).

inverse_product(Numerator, Denominator, Existing, Contracted) :-
    (   interval_divide(Numerator, Denominator, Candidate)
    ->  interval_intersection(Existing, Candidate, Contracted)
    ;   Contracted = Existing
    ).

replace_three(Box0, A, AI, B, BI, C, CI, Box) :-
    box_replace(Box0, A, AI, Box1),
    box_replace(Box1, B, BI, Box2),
    box_replace(Box2, C, CI, Box).

