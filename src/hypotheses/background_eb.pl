:- module(background_eb_hypothesis, [constraints/2]).

:- use_module('../evidence/evidence').
:- use_module('../physics/transit').

constraints(Context, Findings) :-
    findall(Finding, background_finding(Context, Finding), Raw),
    sort(Raw, Findings).

background_finding(Context,
    finding(contaminant_too_faint, contradiction,
            interval_constraint(maximum_blended_depth, MaximumDepth,
                                observed_depth(ObservedDepth)), Evidence)) :-
    maximum_blended_depth(Context, MaximumDepth, FluxEvidence, _),
    measurement(Context, transit_depth, ObservedDepth, fraction, DepthEvidence),
    MaximumDepth = interval(_, MaximumHigh),
    ObservedDepth = interval(ObservedLow, _),
    MaximumHigh < ObservedLow,
    append(FluxEvidence, [DepthEvidence], RawEvidence),
    sort(RawEvidence, Evidence).

background_finding(Context,
    finding(centroid_motion_exceeds_limit, contradiction,
            interval_constraint(predicted_centroid_shift, Predicted,
                                observed_upper_limit(Limit)), Evidence)) :-
    predicted_centroid_shift(Context, Predicted, PredictionEvidence, _),
    measurement(Context, centroid_shift_limit, Limit, arcsec, LimitEvidence),
    Predicted = interval(PredictedLow, _),
    Limit = interval(_, LimitHigh),
    PredictedLow > LimitHigh,
    append(PredictionEvidence, [LimitEvidence], RawEvidence),
    sort(RawEvidence, Evidence).

background_finding(Context,
    finding(contaminant_bright_enough, support,
            interval_constraint(maximum_blended_depth, MaximumDepth,
                                observed_depth(ObservedDepth)), Evidence)) :-
    maximum_blended_depth(Context, MaximumDepth, FluxEvidence, _),
    measurement(Context, transit_depth, ObservedDepth, fraction, DepthEvidence),
    MaximumDepth = interval(_, MaximumHigh),
    ObservedDepth = interval(ObservedLow, _),
    MaximumHigh >= ObservedLow,
    append(FluxEvidence, [DepthEvidence], RawEvidence),
    sort(RawEvidence, Evidence).

background_finding(Context,
    finding(background_binary_not_eliminated, open,
            required_follow_up(centroid_and_contrast_curve), [])) :-
    \+ complete_background_evidence(Context).
background_finding(Context,
    finding(background_binary_survives_current_limits, open,
            required_follow_up(stronger_centroid_or_imaging_limit), [])) :-
    complete_background_evidence(Context),
    \+ background_contradiction(Context).

complete_background_evidence(Context) :-
    measurement(Context, contaminant_delta_magnitude, _, _, _),
    measurement(Context, contaminant_separation, _, _, _),
    measurement(Context, centroid_shift_limit, _, _, _).

background_contradiction(Context) :-
    background_finding(Context, finding(_, contradiction, _, _)),
    !.

