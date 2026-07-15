:- module(branch_and_prune, [
    branch_and_prune/4,
    contract_to_fixpoint/4
]).

:- use_module(contractors).
:- use_module('../quantities/intervals').

/** <module> Deterministic branch-and-prune interval search */

branch_and_prune(InitialBox, Constraints, options(Tolerance, MaxDepth),
                 result(Solutions, Rejections)) :-
    valid_box(InitialBox),
    must_be(list, Constraints),
    must_be(number, Tolerance),
    must_be(integer, MaxDepth),
    Tolerance > 0.0,
    MaxDepth >= 0,
    search(InitialBox, Constraints, Tolerance, MaxDepth, 0, [],
           Solutions, Rejections).

contract_to_fixpoint(Box, Constraints, Result, Trace) :-
    contract_loop(Box, Constraints, 0, 128, [], Result, ReverseTrace),
    reverse(ReverseTrace, Trace).

contract_loop(Box, _, Pass, Maximum, Trace,
              consistent(Box, pass_limit), Trace) :-
    Pass >= Maximum,
    !.
contract_loop(Box0, Constraints, Pass, Maximum, Trace0, Result, Trace) :-
    contract_pass(Constraints, Box0, PassResult, PassEvents),
    reverse(PassEvents, ForwardPassEvents),
    append(ForwardPassEvents, Trace0, Trace1),
    (   PassResult = inconsistent(Core)
    ->  Result = inconsistent(Core),
        Trace = Trace1
    ;   PassResult = consistent(Box1),
        (   Box1 == Box0
        ->  Result = consistent(Box1, fixed_point),
            Trace = Trace1
        ;   NextPass is Pass + 1,
            contract_loop(Box1, Constraints, NextPass, Maximum, Trace1,
                          Result, Trace)
        )
    ).

contract_pass([], Box, consistent(Box), []).
contract_pass([Constraint|Rest], Box0, Result, [Event|Events]) :-
    contract(Constraint, Box0, Outcome, Event),
    (   Outcome = inconsistent(Core)
    ->  Result = inconsistent(Core),
        Events = []
    ;   Outcome = consistent(Box1),
        contract_pass(Rest, Box1, Result, Events)
    ).

search(Box0, Constraints, Tolerance, MaxDepth, Depth, BranchTrace,
       Solutions, Rejections) :-
    contract_to_fixpoint(Box0, Constraints, Contracted, ContractTrace),
    append(BranchTrace, ContractTrace, ProofTrace),
    (   Contracted = inconsistent(Core)
    ->  Solutions = [],
        Rejections = [rejection(Core, proof(ProofTrace))]
    ;   Contracted = consistent(Box, FixpointStatus),
        (   converged(Box, Tolerance)
        ->  Solutions = [solution(Box, converged,
                                  proof([fixpoint(FixpointStatus)|ProofTrace]))],
            Rejections = []
        ;   Depth >= MaxDepth
        ->  Solutions = [solution(Box, depth_limit,
                                  proof([fixpoint(FixpointStatus)|ProofTrace]))],
            Rejections = []
        ;   split_widest(Box, Left, Right, SplitEvent),
            NextDepth is Depth + 1,
            search(Left, Constraints, Tolerance, MaxDepth, NextDepth,
                   [SplitEvent|ProofTrace], LeftSolutions, LeftRejections),
            search(Right, Constraints, Tolerance, MaxDepth, NextDepth,
                   [SplitEvent|ProofTrace], RightSolutions, RightRejections),
            append(LeftSolutions, RightSolutions, Solutions),
            append(LeftRejections, RightRejections, Rejections)
        )
    ).

converged(Box, Tolerance) :-
    forall(member(_-Interval, Box),
           ( interval_width(Interval, Width),
             Width =< Tolerance
           )).

split_widest(Box, Left, Right,
             branch(Variable, interval(Low, High), at(Midpoint))) :-
    findall(Width-Name-Interval,
            ( member(Name-Interval, Box),
              interval_width(Interval, Width)
            ),
            Widths),
    keysort(Widths, Sorted),
    reverse(Sorted, [_-Variable-interval(Low, High)|_]),
    interval_midpoint(interval(Low, High), Midpoint),
    Low < Midpoint,
    Midpoint < High,
    box_replace(Box, Variable, interval(Low, Midpoint), Left),
    box_replace(Box, Variable, interval(Midpoint, High), Right).

