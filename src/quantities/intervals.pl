:- module(intervals, [
    interval_valid/1,
    interval_point/2,
    interval_bounds/3,
    interval_add/3,
    interval_subtract/3,
    interval_multiply/3,
    interval_divide/3,
    interval_scale/3,
    interval_sqrt/2,
    interval_power/3,
    interval_log10/2,
    interval_asin/2,
    interval_sin/2,
    interval_intersection/3,
    interval_hull/3,
    interval_contains/2,
    interval_disjoint/2,
    interval_width/2,
    interval_midpoint/2,
    interval_less_than/2,
    interval_greater_than/2
]).

/** <module> Conservative floating-point intervals

Every arithmetic operation expands its result by one representable float in
each direction.  This is deliberately small and auditable; it is not a claim
of correctly-rounded transcendental arithmetic on every platform.
*/

interval_valid(interval(Low, High)) :-
    number(Low),
    number(High),
    Low =< High.

interval_point(Value, interval(Float, Float)) :-
    must_be(number, Value),
    Float is float(Value).

interval_bounds(Interval, Low, High) :-
    must_be_interval(Interval),
    Interval = interval(Low, High).

interval_add(A, B, interval(Low, High)) :-
    bounds(A, AL, AH),
    bounds(B, BL, BH),
    round_down(AL + BL, Low),
    round_up(AH + BH, High).

interval_subtract(A, B, interval(Low, High)) :-
    bounds(A, AL, AH),
    bounds(B, BL, BH),
    round_down(AL - BH, Low),
    round_up(AH - BL, High).

interval_multiply(A, B, interval(Low, High)) :-
    bounds(A, AL, AH),
    bounds(B, BL, BH),
    Products = [AL*BL, AL*BH, AH*BL, AH*BH],
    maplist(eval_float, Products, Values),
    min_list(Values, RawLow),
    max_list(Values, RawHigh),
    round_down(RawLow, Low),
    round_up(RawHigh, High).

interval_divide(_, B, _) :-
    bounds(B, Low, High),
    Low =< 0.0,
    High >= 0.0,
    !,
    fail.
interval_divide(A, B, Result) :-
    bounds(B, Low, High),
    round_down(1.0 / High, ReciprocalLow0),
    round_up(1.0 / Low, ReciprocalHigh0),
    ReciprocalLow is min(ReciprocalLow0, ReciprocalHigh0),
    ReciprocalHigh is max(ReciprocalLow0, ReciprocalHigh0),
    interval_multiply(A, interval(ReciprocalLow, ReciprocalHigh), Result).

interval_scale(Interval, Factor, Result) :-
    must_be(number, Factor),
    interval_multiply(Interval, interval(Factor, Factor), Result).

interval_sqrt(Interval, interval(Low, High)) :-
    bounds(Interval, RawLow, RawHigh),
    RawHigh >= 0.0,
    DomainLow is max(0.0, RawLow),
    (   DomainLow =:= 0.0
    ->  Low = 0.0
    ;   round_down(sqrt(DomainLow), Low)
    ),
    round_up(sqrt(RawHigh), High).

interval_power(Interval, Exponent, interval(Low, High)) :-
    must_be(number, Exponent),
    bounds(Interval, RawLow, RawHigh),
    RawLow >= 0.0,
    Exponent >= 0.0,
    round_down(RawLow ** Exponent, Low0),
    round_up(RawHigh ** Exponent, High0),
    Low is max(0.0, Low0),
    High = High0.

interval_log10(Interval, interval(Low, High)) :-
    bounds(Interval, RawLow, RawHigh),
    RawLow > 0.0,
    round_down(log10(RawLow), Low),
    round_up(log10(RawHigh), High).

interval_asin(Interval, interval(Low, High)) :-
    bounds(Interval, RawLow, RawHigh),
    RawLow >= -1.0,
    RawHigh =< 1.0,
    round_down(asin(RawLow), Low),
    round_up(asin(RawHigh), High).

interval_sin(Interval, interval(Low, High)) :-
    bounds(Interval, RawLow, RawHigh),
    HalfPi is pi / 2.0,
    RawLow >= -HalfPi,
    RawHigh =< HalfPi,
    round_down(sin(RawLow), Low),
    round_up(sin(RawHigh), High).

interval_intersection(A, B, interval(Low, High)) :-
    bounds(A, AL, AH),
    bounds(B, BL, BH),
    Low is max(AL, BL),
    High is min(AH, BH),
    Low =< High.

interval_hull(A, B, interval(Low, High)) :-
    bounds(A, AL, AH),
    bounds(B, BL, BH),
    Low is min(AL, BL),
    High is max(AH, BH).

interval_contains(Interval, Value) :-
    bounds(Interval, Low, High),
    Value >= Low,
    Value =< High.

interval_disjoint(A, B) :-
    bounds(A, AL, AH),
    bounds(B, BL, BH),
    (AH < BL ; BH < AL).

interval_width(Interval, Width) :-
    bounds(Interval, Low, High),
    Width is High - Low.

interval_midpoint(Interval, Midpoint) :-
    bounds(Interval, Low, High),
    Midpoint is Low + (High - Low) / 2.0.

interval_less_than(A, B) :-
    bounds(A, _, AH),
    bounds(B, BL, _),
    AH < BL.

interval_greater_than(A, B) :-
    interval_less_than(B, A).

bounds(Interval, Low, High) :-
    must_be_interval(Interval),
    Interval = interval(Low, High).

must_be_interval(Interval) :-
    (   interval_valid(Interval)
    ->  true
    ;   throw(error(domain_error(interval, Interval), _))
    ).

eval_float(Expression, Value) :-
    Value is float(Expression).

round_down(Expression, Rounded) :-
    Value is float(Expression),
    Rounded is nexttoward(Value, -1.0Inf).

round_up(Expression, Rounded) :-
    Value is float(Expression),
    Rounded is nexttoward(Value, 1.0Inf).
