:- module(exoproof_prng, [
    seed_state/2,
    uniform/3,
    uniform_range/5,
    choose/4
]).

/** <module> Small, replayable pseudo-random number generator

The Park-Miller generator is deliberately implemented here instead of using
SWI-Prolog's process-global random state.  A population instance is therefore
replayable from the seed recorded in its provenance term.
*/

seed_state(SeedTerm, State) :-
    term_hash(SeedTerm, Hash),
    State is 1 + (abs(Hash) mod 2147483646).

uniform(State0, Value, State) :-
    State is (State0 * 48271) mod 2147483647,
    Value is State / 2147483647.0.

uniform_range(Low, High, State0, Value, State) :-
    uniform(State0, Unit, State),
    Value is Low + (High - Low) * Unit.

choose(List, State0, Element, State) :-
    must_be(list, List),
    List \= [],
    uniform(State0, Unit, State),
    length(List, Count),
    Index is min(Count - 1, floor(Unit * Count)),
    nth0(Index, List, Element).

