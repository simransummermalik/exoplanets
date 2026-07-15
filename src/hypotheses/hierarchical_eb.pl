:- module(hierarchical_eb_hypothesis, [constraints/2]).

constraints(_Context, [
    finding(hierarchical_binary_not_eliminated, open,
            required_follow_up(high_resolution_imaging_and_multicolor_transit), [])
]).

