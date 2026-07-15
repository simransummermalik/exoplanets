:- module(target_eb_hypothesis, [constraints/2]).

:- use_module('../evidence/evidence').
:- use_module('../physics/transit').
:- use_module('../quantities/intervals').
:- use_module('../quantities/units').

constraints(Context, Findings) :-
    findall(Finding, eb_finding(Context, Finding), Raw),
    sort(Raw, Findings).

eb_finding(Context,
    finding(shallow_nongrazing_stellar_companion_impossible, contradiction,
            joint_constraint(companion_radius(Radius), ingress_fraction(Ingress),
                             minimum_stellar_radius(Minimum)), Evidence)) :-
    companion_radius(Context, Radius, RadiusEvidence, _),
    ingress_fraction(Context, Ingress, IngressEvidence, _),
    physical_constant(minimum_stellar_radius_earth, Minimum),
    Radius = interval(_, RadiusHigh),
    Ingress = interval(_, IngressHigh),
    RadiusHigh < Minimum,
    IngressHigh < 0.20,
    append(RadiusEvidence, IngressEvidence, RawEvidence),
    sort(RawEvidence, Evidence).

eb_finding(Context,
    finding(odd_even_supports_binary, support,
            threshold(odd_even_significance, Significance, at_least_sigma(3.0)),
            [Evidence])) :-
    measurement(Context, odd_even_significance, Significance, sigma, Evidence),
    Significance = interval(Low, _),
    Low >= 3.0.
eb_finding(Context,
    finding(secondary_eclipse_supports_binary, support,
            detected(secondary_eclipse, Depth), [Evidence])) :-
    measurement(Context, secondary_eclipse_depth, Depth, fraction, Evidence),
    Depth = interval(Low, _),
    Low > 0.005.

eb_finding(Context,
    finding(target_binary_not_eliminated, open,
            required_follow_up(radial_velocity_or_spectral_line_search), [])) :-
    \+ shallow_nongrazing_rejected(Context),
    \+ binary_positive_evidence(Context).

shallow_nongrazing_rejected(Context) :-
    eb_finding(Context, finding(shallow_nongrazing_stellar_companion_impossible,
                                contradiction, _, _)).

binary_positive_evidence(Context) :-
    eb_finding(Context, finding(_, support, _, _)),
    !.

