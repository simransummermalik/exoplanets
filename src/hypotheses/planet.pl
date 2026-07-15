:- module(planet_hypothesis, [constraints/2]).

:- use_module('../evidence/evidence').
:- use_module('../physics/transit').
:- use_module('../quantities/intervals').
:- use_module('../quantities/units').

constraints(Context, Findings) :-
    findall(Finding, planet_finding(Context, Finding), Raw),
    sort(Raw, Findings).

planet_finding(Context,
    finding(radius_is_planet_sized, support,
            interval_constraint(companion_radius, Radius, allowed(0.0, Maximum)),
            Evidence)) :-
    companion_radius(Context, Radius, Evidence, _),
    physical_constant(generous_planet_radius_upper_earth, Maximum),
    \+ interval_disjoint(Radius, interval(0.0, Maximum)).
planet_finding(Context,
    finding(radius_exceeds_planet_model, contradiction,
            interval_constraint(companion_radius, Radius, allowed(0.0, Maximum)),
            Evidence)) :-
    companion_radius(Context, Radius, Evidence, _),
    physical_constant(generous_planet_radius_upper_earth, Maximum),
    interval_greater_than(Radius, interval(Maximum, Maximum)).

planet_finding(Context,
    finding(duration_geometrically_possible, support,
            interval_constraint(observed_duration, Observed,
                                central_circular_upper_with_tolerance(TolerantMaximum)),
            Evidence)) :-
    duration_evidence(Context, Observed, TolerantMaximum, Evidence),
    Observed = interval(ObservedLow, _),
    TolerantMaximum = interval(_, MaximumHigh),
    ObservedLow =< MaximumHigh.
planet_finding(Context,
    finding(duration_exceeds_geometry, contradiction,
            interval_constraint(observed_duration, Observed,
                                central_circular_upper_with_tolerance(TolerantMaximum)),
            Evidence)) :-
    duration_evidence(Context, Observed, TolerantMaximum, Evidence),
    Observed = interval(ObservedLow, _),
    TolerantMaximum = interval(_, MaximumHigh),
    ObservedLow > MaximumHigh.

planet_finding(Context,
    finding(odd_even_consistent, support,
            threshold(odd_even_significance, Significance, below_sigma(3.0)),
            [Evidence])) :-
    measurement(Context, odd_even_significance, Significance, sigma, Evidence),
    Significance = interval(_, High),
    High < 3.0.
planet_finding(Context,
    finding(odd_even_inconsistent, contradiction,
            threshold(odd_even_significance, Significance, at_least_sigma(3.0)),
            [Evidence])) :-
    measurement(Context, odd_even_significance, Significance, sigma, Evidence),
    Significance = interval(Low, _),
    Low >= 3.0.
planet_finding(Context,
    finding(odd_even_inconclusive, open,
            threshold(odd_even_significance, Significance, crosses_sigma(3.0)),
            [Evidence])) :-
    measurement(Context, odd_even_significance, Significance, sigma, Evidence),
    Significance = interval(Low, High),
    Low < 3.0,
    High >= 3.0.

planet_finding(Context,
    finding(no_bright_secondary_eclipse, support,
            upper_limit(secondary_eclipse, Limit), [Evidence])) :-
    measurement(Context, secondary_eclipse_limit, Limit, fraction, Evidence),
    Limit = interval(_, High),
    High =< 0.005.
planet_finding(Context,
    finding(bright_secondary_eclipse, contradiction,
            detected(secondary_eclipse, Depth, model_upper(0.005)), [Evidence])) :-
    measurement(Context, secondary_eclipse_depth, Depth, fraction, Evidence),
    Depth = interval(Low, _),
    Low > 0.005.

planet_finding(Context,
    finding(transit_and_catalog_density_overlap, support,
            interval_constraint(transit_density, TransitDensity,
                                catalog_density(CatalogDensity)), Evidence)) :-
    density_evidence(Context, TransitDensity, CatalogDensity, Evidence),
    interval_intersection(TransitDensity, CatalogDensity, _).
planet_finding(Context,
    finding(circular_single_star_density_mismatch, open,
            assumption_check([circular_orbit, single_unblended_star],
                             transit_density(TransitDensity),
                             catalog_density(CatalogDensity)), Evidence)) :-
    density_evidence(Context, TransitDensity, CatalogDensity, Evidence),
    interval_disjoint(TransitDensity, CatalogDensity).

planet_finding(Context,
    finding(missing_required_measurement(Quantity), open,
            required_measurement(Quantity), [])) :-
    member(Quantity, [period, transit_depth, transit_duration,
                      stellar_radius, stellar_mass, odd_even_significance]),
    \+ measurement(Context, Quantity, _, _, _).
planet_finding(Context,
    finding(missing_secondary_eclipse_constraint, open,
            required_follow_up(secondary_eclipse_search), [])) :-
    \+ measurement(Context, secondary_eclipse_limit, _, _, _),
    \+ measurement(Context, secondary_eclipse_depth, _, _, _).

duration_evidence(Context, Observed, TolerantMaximum, Evidence) :-
    measurement(Context, transit_duration, Observed, hours, DurationEvidence),
    central_transit_duration_upper(Context, Maximum, PhysicsEvidence, _),
    interval_scale(Maximum, 1.10, TolerantMaximum),
    append([DurationEvidence], PhysicsEvidence, RawEvidence),
    sort(RawEvidence, Evidence).

density_evidence(Context, TransitDensity, CatalogDensity, Evidence) :-
    transit_stellar_density(Context, TransitDensity, TransitEvidence, _),
    catalog_stellar_density(Context, CatalogDensity, CatalogEvidence, _),
    append(TransitEvidence, CatalogEvidence, RawEvidence),
    sort(RawEvidence, Evidence).

