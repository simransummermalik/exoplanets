:- module(evidence, [
    available_target/3,
    context/3,
    measurement/5,
    measurement/6,
    evidence_source/2,
    reference_disposition/2,
    known_fault/2
]).

:- use_module('../../corpus/demo', []).
:- use_module('../quantities/intervals').
:- use_module('../quantities/units').

available_target(Target, Label, Kind) :-
    demo_corpus:target(Target, Label, Kind).

context(Target, Faults, context(Target, Faults)) :-
    must_be(atom, Target),
    must_be(list, Faults),
    maplist(validate_fault, Faults).

measurement(context(Target, Faults), Quantity, Interval, Unit,
            evidence(Id, Source, original(Original, OriginalUnit), faults(Applied))) :-
    !,
    demo_corpus:observation(Target, Id, Quantity, Original, OriginalUnit, Source),
    canonical_unit(Quantity, Unit),
    convert_with_faults(Quantity, Original, OriginalUnit, Unit, Faults, Interval, Applied).
measurement(Target, Quantity, Interval, Unit, Provenance) :-
    must_be(atom, Target),
    measurement(context(Target, []), Quantity, Interval, Unit, Provenance).

measurement(Context, Quantity, Interval, Unit, Provenance, Id) :-
    measurement(Context, Quantity, Interval, Unit, Provenance),
    Provenance = evidence(Id, _, _, _).

evidence_source(Id, source(Owner, Title, Location, Retrieved)) :-
    demo_corpus:source(Id, Owner, Title, Location, Retrieved).

reference_disposition(Target, Disposition) :-
    demo_corpus:reference_disposition(Target, Disposition).

known_fault(stellar_radius_doubled,
            'Multiply the stellar-radius interval by two').
known_fault(duration_hours_as_days,
            'Interpret hour-valued duration fields as days (multiply by 24)').
known_fault(depth_percent_as_fraction,
            'Skip percent-to-fraction conversion for transit depth').
known_fault(centroid_limit_x10,
            'Weaken the centroid-motion upper limit by a factor of ten').

validate_fault(Fault) :-
    (   known_fault(Fault, _)
    ->  true
    ;   throw(error(domain_error(known_fault, Fault), _))
    ).

convert_with_faults(Quantity, Original, OriginalUnit, Unit, Faults, Interval, Applied) :-
    (   Quantity == transit_depth,
        OriginalUnit == percent,
        memberchk(depth_percent_as_fraction, Faults)
    ->  Base = Original,
        Applied0 = [depth_percent_as_fraction]
    ;   convert_interval(Original, OriginalUnit, Unit, Base),
        Applied0 = []
    ),
    apply_numeric_faults(Faults, Quantity, Base, Interval, Applied0, Applied).

apply_numeric_faults([], _, Interval, Interval, Applied, Applied).
apply_numeric_faults([Fault|Rest], Quantity, Input, Output, Applied0, Applied) :-
    apply_numeric_fault(Fault, Quantity, Input, Next, DidApply),
    (   DidApply == true
    ->  append(Applied0, [Fault], Applied1)
    ;   Applied1 = Applied0
    ),
    apply_numeric_faults(Rest, Quantity, Next, Output, Applied1, Applied).

apply_numeric_fault(stellar_radius_doubled, stellar_radius, Input, Output, true) :-
    !,
    interval_scale(Input, 2.0, Output).
apply_numeric_fault(duration_hours_as_days, Quantity, Input, Output, true) :-
    memberchk(Quantity, [transit_duration, ingress_duration]),
    !,
    interval_scale(Input, 24.0, Output).
apply_numeric_fault(centroid_limit_x10, centroid_shift_limit, Input, Output, true) :-
    !,
    interval_scale(Input, 10.0, Output).
apply_numeric_fault(_, _, Input, Input, false).
