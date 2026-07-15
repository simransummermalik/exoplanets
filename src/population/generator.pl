:- module(population_generator, [
    scenario_names/1,
    generated_population/5,
    generated_population/6,
    generated_population/7,
    morton_population/2,
    scenario_existence_probability/3,
    observed_signal_shape/3,
    observed_signal_shape/4,
    population_evidence_items/1,
    population_sources/2
]).

:- use_module('../../corpus/population').
:- use_module('../evidence/evidence').
:- use_module('../quantities/intervals').
:- use_module(mist).
:- use_module(trilegal).
:- use_module(prng).

/** <module> Target-specific five-scenario population synthesis

The generated terms are intentionally verbose: every draw retains the stars,
orbit, dilution, predicted observables, demographic approximation, seed and
input sources needed to replay or challenge the calculation.
*/

scenario_names([transiting_planet,
                target_eclipsing_binary,
                hierarchical_eclipsing_binary,
                background_eclipsing_binary,
                background_transiting_planet]).

generated_population(Target, Scenario, Count, Seed, Population) :-
    generated_population(Target, Scenario, Count, Seed,
                         evidence_policy(exclude([])), Population).

generated_population(Target, Scenario, Count, Seed, EvidencePolicy, Population) :-
    generated_population(Target, Scenario, Count, Seed, EvidencePolicy,
                         naive, Population).

generated_population(Target, Scenario, Count, Seed, EvidencePolicy,
                     Sampler, Population) :-
    population_corpus:target_population_input(Target, _),
    scenario_names(Scenarios),
    memberchk(Scenario, Scenarios),
    must_be(integer, Count),
    Count > 0,
    seed_state(population(Target, Scenario, Seed), State0),
    validate_evidence_policy(EvidencePolicy),
    validate_sampler(Sampler),
    generate_instances(1, Count, Target, Scenario, EvidencePolicy, Sampler, Seed,
                       State0, Population, _).

generate_instances(Index, Count, Target, Scenario, EvidencePolicy, Sampler,
                   Seed, State0,
                   Instances, State) :-
    (   Index > Count
    ->  Instances = [],
        State = State0
    ;   Instances = [Instance|Rest],
        once(generate_instance(Scenario, Target, EvidencePolicy, Sampler,
                               Seed, Index, State0, Instance, State1)),
        Next is Index + 1,
        generate_instances(Next, Count, Target, Scenario, EvidencePolicy,
                           Sampler, Seed, State1, Rest, State)
    ).

morton_population(Rich, Morton) :-
    maplist(morton_instance, Rich, Morton).

morton_instance(
    instance(scenario(Scenario), _, _, _,
             orbit(_, semi_major_axis_solar(A), eccentricity(E),
                   omega_radians(Omega), _, eclipse_kind(Kind),
                   radii_solar(R1, R2)),
             _, _,
             predicted_observables(shape(Depth, Duration, Slope), _, _),
             appropriate(Bool, _), prior_weight(Weight),
             population_provenance(_, seed(Seed), index(Index), _, _)),
    instance(draw(Scenario, Seed, Index), orbit(R1, R2, A, E, Omega, Kind),
             appropriate(Bool), shape(Depth, Duration, Slope),
             importance_weight(Weight))).

population_sources(Target, sources(Mist, Trilegal, Binary, Planet)) :-
    mist_population_metadata(Target, Mist),
    trilegal_population_metadata(Target, Trilegal),
    Binary = binary_demographics(
                 raghavan_2010_declared_approximation,
                 multiplicity_fraction(0.46), mass_ratio(uniform_0p1_1),
                 eccentricity(short_period_tidally_circularized)),
    Planet = planet_demographics(
                 morton_2012_declared_approximation,
                 radius_distribution(power_law_minus_2, earth_radii(0.5, 20.0))).

observed_signal_shape(Target,
        ObservedShape, Bandwidth) :-
    observed_signal_shape(Target, evidence_policy(exclude([])),
                          ObservedShape, Bandwidth).

observed_signal_shape(Target, EvidencePolicy,
        observed_shape(shape(Depth, Duration, Slope),
                       sigma(DepthSigma, DurationSigma, SlopeSigma)),
        bandwidth(DepthBandwidth, DurationBandwidth, SlopeBandwidth)) :-
    validate_evidence_policy(EvidencePolicy),
    central_measurement(Target, transit_depth, Depth, DepthHalfWidth),
    duration_observation(Target, EvidencePolicy, Duration, DurationHalfWidth),
    slope_observation(Target, EvidencePolicy, Duration, Slope, SlopeSigma0),
    DepthSigma is max(1.0e-6, DepthHalfWidth),
    DurationSigma is max(0.002, DurationHalfWidth),
    SlopeSigma is SlopeSigma0,
    DepthBandwidth is max(2.0e-5, 2.0 * DepthSigma),
    ( evidence_enabled(EvidencePolicy, transit_duration)
    -> DurationBandwidth is max(0.04, 2.0 * DurationSigma)
    ;  DurationBandwidth = 1.0
    ),
    ( evidence_enabled(EvidencePolicy, ingress_duration),
      evidence_enabled(EvidencePolicy, transit_duration)
    -> SlopeBandwidth is max(2.0, 2.0 * SlopeSigma)
    ;  SlopeBandwidth = 1.0
    ).

duration_observation(Target, Policy, Duration, HalfWidth) :-
    (   evidence_enabled(Policy, transit_duration)
    ->  central_measurement(Target, transit_duration, Duration, HalfWidth)
    ;   Duration = 0.0,
        HalfWidth = 1.0e6
    ).

slope_observation(Target, Policy, Duration, Slope, SlopeSigma) :-
    (   evidence_enabled(Policy, ingress_duration),
        evidence_enabled(Policy, transit_duration)
    ->  central_measurement(Target, ingress_duration, Ingress, IngressHalfWidth),
        Ingress > 0.0,
        Slope is Duration / Ingress,
        central_measurement(Target, transit_duration, TransitDuration, DurationHalfWidth),
        RelativeVariance is (DurationHalfWidth / TransitDuration) ** 2 +
                             (IngressHalfWidth / Ingress) ** 2,
        SlopeSigma is max(0.5, Slope * sqrt(RelativeVariance))
    ;   Slope = 0.0,
        SlopeSigma = 1.0e6
    ).

population_evidence_items([
    evidence_item(period, required, orbital_scale),
    evidence_item(transit_depth, required, planet_radius_and_shape),
    evidence_item(transit_duration, likelihood, duration_and_slope_shape_coordinates),
    evidence_item(ingress_duration, likelihood, slope_shape_coordinate),
    evidence_item(stellar_mass, required, orbital_scale),
    evidence_item(stellar_radius, required, radius_ratio_and_geometry),
    evidence_item(secondary_eclipse_limit, filter, appropriate_eclipse),
    evidence_item(centroid_shift_limit, filter, appropriate_background_source),
    evidence_item(odd_even_significance, unused, deterministic_audit_only),
    evidence_item(contaminant_separation, unused, generated_field_population),
    evidence_item(contaminant_delta_magnitude, unused, generated_field_population)
]).

scenario_existence_probability(_, transiting_planet, 1.0).
scenario_existence_probability(_, target_eclipsing_binary, 0.05).
scenario_existence_probability(_, hierarchical_eclipsing_binary, 0.12).
scenario_existence_probability(Target, background_eclipsing_binary, Probability) :-
    expected_field_stars(Target, Expected),
    Probability is 1.0 - exp(-Expected * 0.05).
scenario_existence_probability(Target, background_transiting_planet, Probability) :-
    expected_field_stars(Target, Expected),
    Probability is 1.0 - exp(-Expected * 0.40).

expected_field_stars(Target, Expected) :-
    trilegal_star_count(Target, Count),
    population_corpus:target_population_input(Target, Input),
    Input = target_input(_, _, _, _, _, confusion_radius_arcsec(Radius), _, _),
    AreaSquareDegrees is pi * (Radius / 3600.0) ** 2,
    Expected is (Count / 0.1) * AreaSquareDegrees.

generate_instance(transiting_planet, Target, _Policy, Sampler,
                  Seed, Index, State0, Instance, State) :-
    target_model(Target, Foreground, M1, R1, Kp1, Period),
    central_measurement(Target, transit_depth, ObservedDepth, _),
    RadiusEarth0 is sqrt(ObservedDepth) * R1 * 109.076,
    stratified_unit(Sampler, local_planet_radius, Index, State0,
                    RadiusUnit, RadiusWeight, State1),
    RadiusFactor is 0.75 + 0.50 * RadiusUnit,
    RadiusEarth is RadiusEarth0 * RadiusFactor,
    R2 is RadiusEarth / 109.076,
    draw_orbit(Target, Period, M1, 0.0, R1, R2, Sampler, planet_impact, Index,
               State1, Orbit, OrbitWeight, State2),
    Orbit = orbit(_, _, _, _, impact_parameter(B), _, _),
    eclipse_shape(Period, R1, R2, Orbit, IntrinsicDepth, Duration, Slope),
    Depth = IntrinsicDepth,
    flux(Kp1, F1),
    Weight is RadiusWeight * OrbitWeight,
    State = State2,
    Instance = instance(
        scenario(transiting_planet), Foreground, contaminating_star(none),
        companion(planet, radius_earth(RadiusEarth)), Orbit,
        intrinsic_eclipse(depth(IntrinsicDepth), impact_parameter(B)),
        dilution(fluxes(F1, 0.0), factor(1.0)),
        predicted_observables(shape(Depth, Duration, Slope),
                              secondary_depth(0.0), centroid_shift_arcsec(0.0)),
        appropriate(true, [planet_radius_model, no_secondary_eclipse,
                           on_target_centroid]),
        prior_weight(Weight),
        population_provenance(generator(exoproof_population_v2,
                                        sampler(Sampler), weight(Weight)),
                              seed(Seed), index(Index),
                              demographics(radius_power_law_local_draw),
                              sources([nasa_pscomppars_20260714]))).

generate_instance(target_eclipsing_binary, Target, Policy, Sampler, Seed, Index,
                  State0, Instance, State) :-
    target_model(Target, Foreground, M1, R1, Kp1, Period),
    draw_mass_ratio(Sampler, target_binary_mass_ratio, Index,
                    State0, Q, QWeight, State1),
    companion_star(Target, M1, Q, bound_to_target, Star2, M2, R2, Kp2),
    draw_orbit(Target, Period, M1, M2, R1, R2, Sampler, target_binary_impact, Index,
               State1, Orbit, OrbitWeight, State2),
    eclipse_shape(Period, R1, R2, Orbit, IntrinsicDepth, Duration, Slope),
    flux(Kp1, F1), flux(Kp2, F2),
    diluted_depth(IntrinsicDepth, F1, F2, 0.0, Depth),
    Secondary is F2 / (F1 + F2),
    DilutionFactor is F1 / (F1 + F2),
    appropriate_followup(Target, Policy, Secondary, 0.0, Appropriate, Reasons),
    Weight is QWeight * OrbitWeight,
    State = State2,
    Instance = instance(
        scenario(target_eclipsing_binary), Foreground, contaminating_star(none),
        companion(star(Star2), mass_ratio(Q)), Orbit,
        intrinsic_eclipse(depth(IntrinsicDepth), primary_flux(F1)),
        dilution(fluxes(F1, F2), factor(DilutionFactor)),
        predicted_observables(shape(Depth, Duration, Slope),
                              secondary_depth(Secondary), centroid_shift_arcsec(0.0)),
        appropriate(Appropriate, Reasons), prior_weight(Weight),
        population_provenance(generator(exoproof_population_v2,
                                        sampler(Sampler), weight(Weight)), seed(Seed),
                              index(Index), demographics(binary_prior_v1),
                              sources([mist_v1_2, raghavan_2010_approximation]))).

generate_instance(hierarchical_eclipsing_binary, Target, Policy, Sampler,
                  Seed, Index,
                  State0, Instance, State) :-
    target_model(Target, Foreground, MTarget, _RTarget, KpTarget, Period),
    draw_mass_ratio(Sampler, hierarchical_outer_mass_ratio, Index,
                    State0, OuterQ, OuterWeight, State1),
    companion_star(Target, MTarget, OuterQ, bound_to_target,
                   InnerPrimary, M1, R1, Kp1),
    draw_mass_ratio(Sampler, hierarchical_inner_mass_ratio, Index,
                    State1, InnerQ, InnerWeight, State2),
    companion_star(Target, M1, InnerQ, bound_to_target,
                   InnerSecondary, M2, R2, Kp2),
    draw_orbit(Target, Period, M1, M2, R1, R2, Sampler, hierarchical_impact, Index,
               State2, Orbit, OrbitWeight, State3),
    eclipse_shape(Period, R1, R2, Orbit, IntrinsicDepth, Duration, Slope),
    flux(KpTarget, Ft), flux(Kp1, F1), flux(Kp2, F2),
    diluted_depth(IntrinsicDepth, F1, F2, Ft, Depth),
    Secondary is F2 / (Ft + F1 + F2),
    DilutionFactor is F1 / (Ft + F1 + F2),
    appropriate_followup(Target, Policy, Secondary, 0.0, Appropriate, Reasons),
    Weight is OuterWeight * InnerWeight * OrbitWeight,
    State = State3,
    Instance = instance(
        scenario(hierarchical_eclipsing_binary), Foreground,
        contaminating_star(bound_system(InnerPrimary)),
        companion(star(InnerSecondary), mass_ratios(OuterQ, InnerQ)), Orbit,
        intrinsic_eclipse(depth(IntrinsicDepth), primary_flux(F1)),
        dilution(fluxes(Ft, F1+F2), factor(DilutionFactor)),
        predicted_observables(shape(Depth, Duration, Slope),
                              secondary_depth(Secondary), centroid_shift_arcsec(0.0)),
        appropriate(Appropriate, Reasons), prior_weight(Weight),
        population_provenance(generator(exoproof_population_v2,
                                        sampler(Sampler), weight(Weight)), seed(Seed),
                              index(Index), demographics(binary_prior_v1),
                              sources([mist_v1_2, raghavan_2010_approximation]))).

generate_instance(background_eclipsing_binary, Target, Policy, Sampler,
                  Seed, Index,
                  State0, Instance, State) :-
    target_model(Target, Foreground, _MT, _RT, KpTarget, Period),
    trilegal_star(Target, State0, Field, State1),
    field_properties(Field, M1, R1, Kp1, Mu0, Av),
    draw_mass_ratio(Sampler, background_binary_mass_ratio, Index,
                    State1, Q, QWeight, State2),
    companion_star(Target, M1, Q, field_at(Mu0, Av), Star2, M2, R2, Kp2),
    draw_orbit(Target, Period, M1, M2, R1, R2, Sampler,
               background_binary_impact, Index,
               State2, Orbit, OrbitWeight, State3),
    eclipse_shape(Period, R1, R2, Orbit, IntrinsicDepth, Duration, Slope),
    flux(KpTarget, Ft), flux(Kp1, F1), flux(Kp2, F2),
    diluted_depth(IntrinsicDepth, F1, F2, Ft, Depth),
    stratified_unit(Sampler, separation_area, Index, State3,
                    SeparationUnit, SeparationWeight, State4),
    target_confusion_radius(Target, ConfusionRadius),
    Separation is ConfusionRadius * sqrt(SeparationUnit),
    centroid_shift(Separation, Ft, F1+F2, Depth, Centroid),
    Secondary is F2 / (Ft + F1 + F2),
    DilutionFactor is F1 / (Ft + F1 + F2),
    appropriate_followup(Target, Policy, Secondary, Centroid, Appropriate, Reasons),
    Weight is QWeight * OrbitWeight * SeparationWeight,
    State = State4,
    Instance = instance(
        scenario(background_eclipsing_binary), Foreground,
        contaminating_star(Field, separation_arcsec(Separation)),
        companion(star(Star2), mass_ratio(Q)), Orbit,
        intrinsic_eclipse(depth(IntrinsicDepth), primary_flux(F1)),
        dilution(fluxes(Ft, F1+F2), factor(DilutionFactor)),
        predicted_observables(shape(Depth, Duration, Slope),
                              secondary_depth(Secondary), centroid_shift_arcsec(Centroid)),
        appropriate(Appropriate, Reasons), prior_weight(Weight),
        population_provenance(generator(exoproof_population_v2,
                                        sampler(Sampler), weight(Weight)), seed(Seed),
                              index(Index), demographics(binary_prior_v1),
                              sources([trilegal_1_7, mist_v1_2,
                                       raghavan_2010_approximation]))).

generate_instance(background_transiting_planet, Target, Policy, Sampler,
                  Seed, Index,
                  State0, Instance, State) :-
    target_model(Target, Foreground, _MT, _RT, KpTarget, Period),
    trilegal_star(Target, State0, Field, State1),
    field_properties(Field, M1, R1, Kp1, _Mu0, _Av),
    flux(KpTarget, Ft), flux(Kp1, F1),
    draw_background_planet_radius(Sampler, Target, R1, Ft, F1, Index,
                                  State1, RadiusEarth, RadiusWeight, State2),
    R2 is RadiusEarth / 109.076,
    draw_orbit(Target, Period, M1, 0.0, R1, R2, Sampler,
               background_planet_impact, Index,
               State2, Orbit, OrbitWeight, State3),
    eclipse_shape(Period, R1, R2, Orbit, IntrinsicDepth, Duration, Slope),
    diluted_depth(IntrinsicDepth, F1, 0.0, Ft, Depth),
    stratified_unit(Sampler, separation_area, Index, State3,
                    SeparationUnit, SeparationWeight, State4),
    target_confusion_radius(Target, ConfusionRadius),
    Separation is ConfusionRadius * sqrt(SeparationUnit),
    centroid_shift(Separation, Ft, F1, Depth, Centroid),
    DilutionFactor is F1 / (Ft + F1),
    appropriate_followup(Target, Policy, 0.0, Centroid, Appropriate, Reasons),
    Weight is RadiusWeight * OrbitWeight * SeparationWeight,
    State = State4,
    Instance = instance(
        scenario(background_transiting_planet), Foreground,
        contaminating_star(Field, separation_arcsec(Separation)),
        companion(planet, radius_earth(RadiusEarth)), Orbit,
        intrinsic_eclipse(depth(IntrinsicDepth), primary_flux(F1)),
        dilution(fluxes(Ft, F1), factor(DilutionFactor)),
        predicted_observables(shape(Depth, Duration, Slope),
                              secondary_depth(0.0), centroid_shift_arcsec(Centroid)),
        appropriate(Appropriate, Reasons), prior_weight(Weight),
        population_provenance(generator(exoproof_population_v2,
                                        sampler(Sampler), weight(Weight)), seed(Seed),
                              index(Index), demographics(planet_radius_prior_v1),
                              sources([trilegal_1_7, morton_2012_approximation]))).

target_model(Target,
        foreground_star(target(Target), mass_solar(Mass), radius_solar(Radius),
                        kepler_mag(Kp), distance_pc(Distance)),
        Mass, Radius, Kp, Period) :-
    central_measurement(Target, stellar_mass, Mass, _),
    central_measurement(Target, stellar_radius, Radius, _),
    central_measurement(Target, period, Period, _),
    population_corpus:target_population_input(Target, Input),
    Input = target_input(_, _, _, distance_pc(Distance, _), kepler_mag(Kp), _, _, _).

companion_star(Target, PrimaryMass, Q, Location,
        star(mass_solar(Mass), radius_solar(Radius), teff_kelvin(Teff),
             log_g(LogG), kepler_mag(Kp)), Mass, Radius, Kp) :-
    DesiredMass is max(0.08, PrimaryMass * Q),
    mist_star(Target, DesiredMass,
              star(mass_solar(Mass), radius_solar(Radius), teff_kelvin(Teff),
                   log_g(LogG), absolute_kepler_mag(AbsoluteKp))),
    apparent_magnitude(Target, Location, AbsoluteKp, Kp).

apparent_magnitude(Target, bound_to_target, Absolute, Apparent) :-
    population_corpus:target_population_input(Target, Input),
    Input = target_input(_, _, _, distance_pc(Distance, _), _, _, _, _),
    Apparent is Absolute + 5.0 * log10(Distance / 10.0).
apparent_magnitude(_, field_at(Mu0, Av), Absolute, Apparent) :-
    Apparent is Absolute + Mu0 + Av.

field_properties(
    field_star(_, _, _, distance_modulus(Mu0), extinction_av(Av),
               mass_solar(Mass), radius_solar(Radius), _, _, kepler_mag(Kp)),
    Mass, Radius, Kp, Mu0, Av).

draw_orbit(Target, Period, M1, M2, R1, R2, Sampler, StratumKey, Index, State0,
        orbit(period_days(Period), semi_major_axis_solar(A), eccentricity(0.0),
              omega_radians(Omega), impact_parameter(B), eclipse_kind(primary),
              radii_solar(R1, R2)), Weight, State) :-
    TotalMass is max(0.01, M1 + M2),
    A is 215.032 * (TotalMass * (Period / 365.25) ** 2) ** (1.0/3.0),
    uniform_range(0.0, 2.0*pi, State0, Omega, State1),
    K is R2 / R1,
    desired_impact_unit(Target, Period, A, R1, K, DesiredImpactUnit),
    draw_impact_unit(Sampler, StratumKey, Index, DesiredImpactUnit,
                     State1, BUnit, Weight, State),
    B is (1.0 + K) * BUnit.

eclipse_shape(Period, R1, R2,
        orbit(_, semi_major_axis_solar(A), _, _, impact_parameter(B), _, _),
        Depth, DurationHours, Slope) :-
    K is R2 / R1,
    Depth is min(1.0, K*K),
    ScaledAxis is A / R1,
    TotalRoot is sqrt(max(0.0, (1.0+K)**2 - B**2)),
    TotalArgument is min(1.0, TotalRoot / ScaledAxis),
    DurationHours is max(1.0e-9, Period / pi * asin(TotalArgument) * 24.0),
    FlatRoot is sqrt(max(0.0, (1.0-K)**2 - B**2)),
    FlatArgument is min(1.0, FlatRoot / ScaledAxis),
    FlatHours is Period / pi * asin(FlatArgument) * 24.0,
    Ingress is max(1.0e-9, (DurationHours - FlatHours) / 2.0),
    Slope is DurationHours / Ingress.

diluted_depth(IntrinsicDepth, EclipsedFlux, CompanionFlux, OtherFlux, Depth) :-
    TotalFlux is EclipsedFlux + CompanionFlux + OtherFlux,
    Depth is IntrinsicDepth * EclipsedFlux / TotalFlux.

centroid_shift(Separation, TargetFlux, BackgroundFlux, Depth, Shift) :-
    Total is TargetFlux + BackgroundFlux,
    Removed is min(BackgroundFlux, Depth * Total),
    Before is Separation * BackgroundFlux / Total,
    RemainingTotal is max(1.0e-30, Total - Removed),
    After is Separation * (BackgroundFlux - Removed) / RemainingTotal,
    Shift is abs(Before - After).

appropriate_followup(Target, Policy, Secondary, Centroid, Appropriate, Reasons) :-
    measurement(Target, secondary_eclipse_limit, interval(_, SecondaryLimit), fraction, _),
    measurement(Target, centroid_shift_limit, interval(_, CentroidLimit), arcsec, _),
    constraint_passes(Policy, secondary_eclipse_limit, Secondary, SecondaryLimit,
                      SecondaryPasses),
    constraint_passes(Policy, centroid_shift_limit, Centroid, CentroidLimit,
                      CentroidPasses),
    (   SecondaryPasses == true, CentroidPasses == true
    ->  Appropriate = true,
        passed_reasons(Policy, Reasons)
    ;   Appropriate = false,
        failed_reasons(Policy, Secondary, SecondaryLimit,
                       Centroid, CentroidLimit, Reasons)
    ).

constraint_passes(Policy, Evidence, _, _, true) :-
    \+ evidence_enabled(Policy, Evidence),
    !.
constraint_passes(_, _, Value, Limit, Passes) :-
    (Value =< Limit -> Passes = true ; Passes = false).

passed_reasons(Policy, Reasons) :-
    findall(Reason,
            ( ( evidence_enabled(Policy, secondary_eclipse_limit),
                Reason = secondary_eclipse_below_limit )
            ; ( evidence_enabled(Policy, centroid_shift_limit),
                Reason = centroid_below_limit )
            ), Reasons).

failed_reasons(Policy, Secondary, Limit, Centroid, CentroidLimit, Reasons) :-
    findall(Reason,
            ( (evidence_enabled(Policy, secondary_eclipse_limit), Secondary > Limit,
               Reason = secondary_eclipse_exceeds_limit(Secondary, Limit))
            ; (evidence_enabled(Policy, centroid_shift_limit), Centroid > CentroidLimit,
               Reason = centroid_shift_exceeds_limit(Centroid, CentroidLimit))
            ), Reasons).

validate_evidence_policy(evidence_policy(exclude(Excluded))) :-
    must_be(list, Excluded),
    !.
validate_evidence_policy(Policy) :-
    throw(error(domain_error(evidence_policy, Policy), _)).

evidence_enabled(evidence_policy(exclude(Excluded)), Evidence) :-
    \+ memberchk(Evidence, Excluded).

target_confusion_radius(Target, Radius) :-
    population_corpus:target_population_input(Target, Input),
    Input = target_input(_, _, _, _, _, confusion_radius_arcsec(Radius), _, _).

central_measurement(Target, Quantity, Midpoint, HalfWidth) :-
    measurement(Target, Quantity, Interval, _, _),
    interval_midpoint(Interval, Midpoint),
    interval_width(Interval, Width),
    HalfWidth is Width / 2.0.

flux(Magnitude, Flux) :-
    Flux is 10.0 ** (-0.4 * Magnitude).

inverse_square_radius(Unit, Radius) :-
    Minimum = 0.5,
    Maximum = 20.0,
    Radius is 1.0 / (1.0/Minimum - Unit * (1.0/Minimum - 1.0/Maximum)).

draw_mass_ratio(Sampler, Key, Index, State0, Q, Weight, State) :-
    draw_mass_ratio_unit(Sampler, Key, Index, State0, Unit, Weight, State),
    Q is 0.10 + 0.90 * Unit.

draw_mass_ratio_unit(naive, _, _, State0, Unit, 1.0, State) :-
    uniform(State0, Unit, State).
draw_mass_ratio_unit(stratified_importance, Key, Index, State0,
                     Unit, Weight, State) :-
    mixture_uniform_window(Key, Index, 0.0, 0.25, State0, Unit, Weight, State).

draw_impact_unit(naive, _, _, _, State0, Unit, 1.0, State) :-
    uniform(State0, Unit, State).
draw_impact_unit(stratified_importance, Key, Index, Center, State0,
                 Unit, Weight, State) :-
    Low is max(0.0, Center - 0.12),
    High is min(1.0, Center + 0.12),
    mixture_uniform_window(Key, Index, Low, High, State0, Unit, Weight, State).

desired_impact_unit(Target, Period, A, R1, K, Unit) :-
    central_measurement(Target, transit_duration, DesiredHours, _),
    Angle is DesiredHours * pi / (Period * 24.0),
    Root is sin(Angle) * A / R1,
    BSquared is max(0.0, (1.0 + K) ** 2 - Root ** 2),
    Unit is min(1.0, sqrt(BSquared) / (1.0 + K)).

mixture_uniform_window(Key, Index, Low0, High0, State0, Unit, Weight, State) :-
    Low is max(0.0, min(1.0, Low0)),
    High is max(Low + 1.0e-9, min(1.0, High0)),
    mixture_digit(Key, Digit),
    Divisor is 2 ** Digit,
    Component is ((Index - 1) // Divisor) mod 2,
    uniform(State0, Draw, State),
    (   Component =:= 0
    ->  Unit = Draw
    ;   Unit is Low + (High - Low) * Draw
    ),
    Width is High - Low,
    (   Unit >= Low, Unit =< High
    ->  ProposalDensity is 0.5 + 0.5 / Width
    ;   ProposalDensity = 0.5
    ),
    Weight is 1.0 / ProposalDensity.

mixture_digit(local_planet_radius, 0).
mixture_digit(planet_impact, 1).
mixture_digit(target_binary_mass_ratio, 0).
mixture_digit(target_binary_impact, 1).
mixture_digit(hierarchical_outer_mass_ratio, 0).
mixture_digit(hierarchical_inner_mass_ratio, 1).
mixture_digit(hierarchical_impact, 2).
mixture_digit(background_binary_mass_ratio, 0).
mixture_digit(background_binary_impact, 1).
mixture_digit(background_planet_impact, 1).
mixture_digit(planet_radius_quantile, 0).

draw_background_planet_radius(naive, _, _, _, _, _, State0,
                              Radius, 1.0, State) :-
    uniform(State0, Unit, State),
    inverse_square_radius(Unit, Radius).
draw_background_planet_radius(stratified_importance, Target, HostRadius,
                              TargetFlux, HostFlux, Index, State0,
                              Radius, Weight, State) :-
    central_measurement(Target, transit_depth, ObservedDepth, _),
    RequiredIntrinsic is ObservedDepth * (TargetFlux + HostFlux) / HostFlux,
    RequiredRadius0 is HostRadius * 109.076 * sqrt(max(0.0, RequiredIntrinsic)),
    RequiredRadius is max(0.5, min(20.0, RequiredRadius0)),
    WindowLow is max(0.5, RequiredRadius * 0.75),
    WindowHigh is min(20.0, RequiredRadius * 1.25),
    mixture_radius(Index, WindowLow, WindowHigh, State0, Radius, Weight, State).

mixture_radius(Index, WindowLow, WindowHigh, State0, Radius, Weight, State) :-
    Component is (Index - 1) mod 2,
    uniform(State0, Draw, State),
    (   Component =:= 0
    ->  inverse_square_radius(Draw, Radius)
    ;   Radius is WindowLow + (WindowHigh - WindowLow) * Draw
    ),
    inverse_square_density(Radius, TargetDensity),
    WindowWidth is max(1.0e-9, WindowHigh - WindowLow),
    (   Radius >= WindowLow, Radius =< WindowHigh
    ->  FocusDensity is 1.0 / WindowWidth
    ;   FocusDensity = 0.0
    ),
    ProposalDensity is 0.5 * TargetDensity + 0.5 * FocusDensity,
    Weight is TargetDensity / ProposalDensity.

inverse_square_density(Radius, Density) :-
    Minimum = 0.5,
    Maximum = 20.0,
    Normalization is 1.0 / (1.0/Minimum - 1.0/Maximum),
    Density is Normalization / (Radius * Radius).

stratified_unit(naive, _, _, State0, Unit, 1.0, State) :-
    uniform(State0, Unit, State).
stratified_unit(stratified_importance, Key, Index, State0, Unit, Weight, State) :-
    stratum_family(Key, Family),
    stratum_bounds(Family, Bounds),
    length(Bounds, StratumCount),
    stratum_digit(Key, Digit),
    Divisor is StratumCount ** Digit,
    StratumIndex is ((Index - 1) // Divisor) mod StratumCount,
    nth0(StratumIndex, Bounds, Low-High),
    uniform(State0, Within, State),
    Unit is Low + (High - Low) * Within,
    Weight is StratumCount * (High - Low).

stratum_family(separation_area, separation_area) :- !.
stratum_family(planet_radius_quantile, planet_radius_quantile) :- !.
stratum_family(local_planet_radius, planet_radius_quantile) :- !.
stratum_family(Key, mass_ratio) :- sub_atom(Key, _, _, _, 'mass_ratio'), !.
stratum_family(_, impact_parameter).

stratum_digit(local_planet_radius, 0).
stratum_digit(planet_impact, 1).
stratum_digit(target_binary_mass_ratio, 0).
stratum_digit(target_binary_impact, 1).
stratum_digit(hierarchical_outer_mass_ratio, 0).
stratum_digit(hierarchical_inner_mass_ratio, 1).
stratum_digit(hierarchical_impact, 2).
stratum_digit(background_binary_mass_ratio, 0).
stratum_digit(background_binary_impact, 1).
stratum_digit(background_planet_impact, 1).
stratum_digit(planet_radius_quantile, 0).
stratum_digit(separation_area, 2).

stratum_bounds(separation_area,
               [0.0-0.0025, 0.0025-0.05, 0.05-1.0]).
stratum_bounds(planet_radius_quantile,
               [0.0-0.50, 0.50-0.90, 0.90-1.0]).
stratum_bounds(mass_ratio,
               [0.0-0.20, 0.20-0.60, 0.60-1.0]).
stratum_bounds(impact_parameter,
               [0.0-0.25, 0.25-0.65, 0.65-1.0]).

validate_sampler(naive) :- !.
validate_sampler(stratified_importance) :- !.
validate_sampler(Sampler) :-
    throw(error(domain_error(population_sampler, Sampler), _)).
