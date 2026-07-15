:- module(background_planet_hypothesis, [constraints/2]).

:- use_module(background_eb, []).

/** <module> Morton's blended background transiting-planet scenario

Milestone one applies only constraints that remain valid even if the background
event were a 100% eclipse: source brightness and centroid motion. A surviving
source remains unresolved until its stellar radius and a planet-radius prior are
available.
*/

constraints(Context, Findings) :-
    background_eb_hypothesis:constraints(Context, BackgroundFindings),
    include(shared_blend_finding, BackgroundFindings, Shared),
    (   member(finding(_, contradiction, _, _), Shared)
    ->  Findings = Shared
    ;   append(Shared,
               [finding(background_planet_not_eliminated, open,
                        required_follow_up(contaminant_characterization_and_transit_localization),
                        [])],
               Findings)
    ).

shared_blend_finding(finding(contaminant_too_faint, contradiction, Detail, Evidence)) :-
    nonvar(Detail), nonvar(Evidence).
shared_blend_finding(finding(centroid_motion_exceeds_limit, contradiction, Detail, Evidence)) :-
    nonvar(Detail), nonvar(Evidence).
shared_blend_finding(finding(contaminant_bright_enough, support, Detail, Evidence)) :-
    nonvar(Detail), nonvar(Evidence).

