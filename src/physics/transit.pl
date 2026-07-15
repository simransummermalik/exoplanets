:- module(transit_physics, [
    radius_ratio/4,
    companion_radius/4,
    semi_major_axis/4,
    scaled_semi_major_axis/4,
    central_transit_duration_upper/4,
    ingress_fraction/4,
    flat_duration/4,
    impact_parameter/4,
    transit_scaled_semi_major_axis/4,
    transit_stellar_density/4,
    catalog_stellar_density/4,
    trapezoid_shape/4,
    contaminant_flux_ratio/4,
    maximum_blended_depth/4,
    predicted_centroid_shift/4,
    maximum_delta_magnitude/4,
    derived_summary/2
]).

:- use_module('../evidence/evidence').
:- use_module('../quantities/intervals').
:- use_module('../quantities/units').

radius_ratio(Context, Ratio, [DepthEvidence],
             derivation(radius_ratio, sqrt(transit_depth))) :-
    measurement(Context, transit_depth, Depth, fraction, DepthEvidence),
    interval_sqrt(Depth, Ratio).

companion_radius(Context, RadiusEarth, [DepthEvidence, RadiusEvidence],
                 derivation(companion_radius,
                            stellar_radius*sqrt(transit_depth))) :-
    radius_ratio(Context, Ratio, [DepthEvidence], _),
    measurement(Context, stellar_radius, StellarSolar, solar_radii, RadiusEvidence),
    convert_interval(StellarSolar, solar_radii, earth_radii, StellarEarth),
    interval_multiply(StellarEarth, Ratio, RadiusEarth).

semi_major_axis(Context, AxisAu, [PeriodEvidence, MassEvidence],
                derivation(semi_major_axis,
                           (stellar_mass*(period/julian_year)^2)^(1/3))) :-
    measurement(Context, period, PeriodDays, days, PeriodEvidence),
    measurement(Context, stellar_mass, MassSolar, solar_masses, MassEvidence),
    physical_constant(days_per_julian_year, DaysPerYear),
    YearFactor is 1.0 / DaysPerYear,
    interval_scale(PeriodDays, YearFactor, PeriodYears),
    interval_power(PeriodYears, 2.0, PeriodSquared),
    interval_multiply(MassSolar, PeriodSquared, KeplerTerm),
    CubeRoot is 1.0 / 3.0,
    interval_power(KeplerTerm, CubeRoot, AxisAu).

scaled_semi_major_axis(Context, Scaled, Evidence,
                       derivation(scaled_semi_major_axis,
                                  semi_major_axis/stellar_radius)) :-
    semi_major_axis(Context, AxisAu, AxisEvidence, _),
    measurement(Context, stellar_radius, StellarRadius, solar_radii, RadiusEvidence),
    convert_interval(AxisAu, au, solar_radii, AxisSolar),
    interval_divide(AxisSolar, StellarRadius, Scaled),
    append(AxisEvidence, [RadiusEvidence], Evidence).

central_transit_duration_upper(Context, DurationHours, Evidence,
                               derivation(central_duration,
                                  period/pi*asin((1+radius_ratio)/(a/r_star)))) :-
    measurement(Context, period, PeriodDays, days, PeriodEvidence),
    radius_ratio(Context, Ratio, RadiusEvidence, _),
    scaled_semi_major_axis(Context, ScaledAxis, AxisEvidence, _),
    interval_add(interval(1.0, 1.0), Ratio, OnePlusRatio),
    interval_divide(OnePlusRatio, ScaledAxis, AsinArgument0),
    clip_unit_interval(AsinArgument0, AsinArgument),
    interval_asin(AsinArgument, Angle),
    PiFactor is 1.0 / pi,
    interval_scale(PeriodDays, PiFactor, PeriodOverPi),
    interval_multiply(PeriodOverPi, Angle, DurationDays),
    convert_interval(DurationDays, days, hours, DurationHours),
    append([PeriodEvidence|RadiusEvidence], AxisEvidence, RawEvidence),
    sort(RawEvidence, Evidence).

ingress_fraction(Context, Fraction, [IngressEvidence, DurationEvidence],
                 derivation(ingress_fraction, ingress_duration/transit_duration)) :-
    measurement(Context, ingress_duration, Ingress, hours, IngressEvidence),
    measurement(Context, transit_duration, Duration, hours, DurationEvidence),
    interval_divide(Ingress, Duration, Fraction).

flat_duration(Context, FlatHours, [IngressEvidence, DurationEvidence],
              derivation(flat_duration,
                         total_duration-2*single_ingress_duration,
                         citation(seager_mallen_ornelas_2003,
                                  observable(t_f)))) :-
    measurement(Context, ingress_duration, Ingress, hours, IngressEvidence),
    measurement(Context, transit_duration, Total, hours, DurationEvidence),
    interval_scale(Ingress, 2.0, BothIngresses),
    interval_subtract(Total, BothIngresses, Candidate),
    interval_intersection(Candidate, interval(0.0, 1.0Inf), FlatHours).

impact_parameter(Context, Impact, Evidence,
                 derivation(impact_parameter, seager_exact_equation(7),
                            assumptions([circular_orbit, dark_companion,
                                         single_unblended_star,
                                         measurable_contact_times]))) :-
    radius_ratio(Context, K, DepthEvidence, _),
    measurement(Context, period, PeriodDays, days, PeriodEvidence),
    measurement(Context, transit_duration, TotalHours, hours, DurationEvidence),
    flat_duration(Context, FlatHours, FlatEvidence, _),
    duration_sine_squared(FlatHours, PeriodDays, FlatSineSquared),
    duration_sine_squared(TotalHours, PeriodDays, TotalSineSquared),
    interval_divide(FlatSineSquared, TotalSineSquared, SineRatio),
    interval_subtract(interval(1.0, 1.0), K, OneMinusK),
    interval_add(interval(1.0, 1.0), K, OnePlusK),
    interval_power(OneMinusK, 2.0, OneMinusKSquared),
    interval_power(OnePlusK, 2.0, OnePlusKSquared),
    interval_multiply(SineRatio, OnePlusKSquared, WeightedOuterChord),
    interval_subtract(OneMinusKSquared, WeightedOuterChord, Numerator),
    interval_subtract(interval(1.0, 1.0), SineRatio, Denominator),
    interval_divide(Numerator, Denominator, ImpactSquared0),
    OnePlusKSquared = interval(_, MaximumImpactSquared),
    interval_intersection(ImpactSquared0,
                          interval(0.0, MaximumImpactSquared), ImpactSquared),
    interval_sqrt(ImpactSquared, Impact),
    append([PeriodEvidence, DurationEvidence|DepthEvidence], FlatEvidence, RawEvidence),
    sort(RawEvidence, Evidence).

transit_scaled_semi_major_axis(Context, Scaled, Evidence,
        derivation(transit_scaled_semi_major_axis, seager_exact_equation(8),
                   assumptions([circular_orbit, dark_companion,
                                single_unblended_star,
                                measurable_contact_times]))) :-
    radius_ratio(Context, K, DepthEvidence, _),
    impact_parameter(Context, Impact, ImpactEvidence, _),
    measurement(Context, period, PeriodDays, days, PeriodEvidence),
    measurement(Context, transit_duration, TotalHours, hours, DurationEvidence),
    duration_sine_squared(TotalHours, PeriodDays, TotalSineSquared),
    interval_add(interval(1.0, 1.0), K, OnePlusK),
    interval_power(OnePlusK, 2.0, OnePlusKSquared),
    interval_power(Impact, 2.0, ImpactSquared),
    interval_subtract(interval(1.0, 1.0), TotalSineSquared, OneMinusSineSquared),
    interval_multiply(ImpactSquared, OneMinusSineSquared, ImpactCorrection),
    interval_subtract(OnePlusKSquared, ImpactCorrection, Numerator0),
    interval_intersection(Numerator0, interval(0.0, 4.0), Numerator),
    interval_divide(Numerator, TotalSineSquared, ScaledSquared),
    interval_sqrt(ScaledSquared, Scaled),
    append([PeriodEvidence, DurationEvidence|DepthEvidence], ImpactEvidence, RawEvidence),
    sort(RawEvidence, Evidence).

transit_stellar_density(Context, DensitySolar, Evidence,
        derivation(transit_stellar_density, seager_exact_equation(9),
                   assumptions([planet_mass_negligible, circular_orbit,
                                dark_companion, single_unblended_star,
                                measurable_contact_times]))) :-
    transit_scaled_semi_major_axis(Context, Scaled, TransitEvidence, _),
    measurement(Context, period, PeriodDays, days, PeriodEvidence),
    interval_power(Scaled, 3.0, ScaledCubed),
    interval_power(PeriodDays, 2.0, PeriodSquared),
    physical_constant(days_per_julian_year, DaysPerYear),
    physical_constant(solar_radii_per_au, SolarRadiiPerAu),
    Constant is (DaysPerYear * DaysPerYear) /
                  (SolarRadiiPerAu * SolarRadiiPerAu * SolarRadiiPerAu),
    interval_divide(interval(Constant, Constant), PeriodSquared, PeriodFactor),
    interval_multiply(PeriodFactor, ScaledCubed, DensitySolar),
    sort([PeriodEvidence|TransitEvidence], Evidence).

catalog_stellar_density(Context, DensitySolar, [MassEvidence, RadiusEvidence],
        derivation(catalog_stellar_density, stellar_mass/stellar_radius^3)) :-
    measurement(Context, stellar_mass, Mass, solar_masses, MassEvidence),
    measurement(Context, stellar_radius, Radius, solar_radii, RadiusEvidence),
    interval_power(Radius, 3.0, RadiusCubed),
    interval_divide(Mass, RadiusCubed, DensitySolar).

trapezoid_shape(Context, shape(Depth, DurationHours, Slope), Evidence,
        derivation(trapezoid_shape,
                   parameters(depth, total_duration,
                              total_duration/single_ingress_duration),
                   citation(morton_2012, section('III.3')))) :-
    measurement(Context, transit_depth, Depth, fraction, DepthEvidence),
    measurement(Context, transit_duration, DurationHours, hours, DurationEvidence),
    measurement(Context, ingress_duration, IngressHours, hours, IngressEvidence),
    interval_divide(DurationHours, IngressHours, Slope),
    sort([DepthEvidence, DurationEvidence, IngressEvidence], Evidence).

contaminant_flux_ratio(Context, FluxRatio, [MagnitudeEvidence],
                       derivation(flux_ratio, 10^(-0.4*delta_magnitude))) :-
    measurement(Context, contaminant_delta_magnitude, DeltaMagnitude, magnitude,
                MagnitudeEvidence),
    DeltaMagnitude = interval(LowMagnitude, HighMagnitude),
    RawLow is 10.0 ** (-0.4 * HighMagnitude),
    RawHigh is 10.0 ** (-0.4 * LowMagnitude),
    Low is nexttoward(RawLow, -1.0Inf),
    High is nexttoward(RawHigh, 1.0Inf),
    FluxRatio = interval(Low, High).

maximum_blended_depth(Context, MaximumDepth, Evidence,
                      derivation(maximum_blended_depth,
                                 contaminant_flux/(1+contaminant_flux))) :-
    contaminant_flux_ratio(Context, FluxRatio, Evidence, _),
    interval_add(interval(1.0, 1.0), FluxRatio, Denominator),
    interval_divide(FluxRatio, Denominator, MaximumDepth).

predicted_centroid_shift(Context, ShiftArcsec, Evidence,
                         derivation(centroid_shift,
                           separation*depth*(1-flux_fraction)/(1-depth))) :-
    measurement(Context, contaminant_separation, Separation, arcsec, SeparationEvidence),
    measurement(Context, transit_depth, Depth, fraction, DepthEvidence),
    contaminant_flux_ratio(Context, FluxRatio, FluxEvidence, _),
    interval_add(interval(1.0, 1.0), FluxRatio, FluxDenominator),
    interval_divide(FluxRatio, FluxDenominator, FluxFraction),
    interval_subtract(interval(1.0, 1.0), FluxFraction, OneMinusFluxFraction),
    interval_subtract(interval(1.0, 1.0), Depth, OneMinusDepth),
    interval_multiply(Separation, Depth, Product0),
    interval_multiply(Product0, OneMinusFluxFraction, Product),
    interval_divide(Product, OneMinusDepth, ShiftArcsec),
    append([SeparationEvidence, DepthEvidence], FluxEvidence, RawEvidence),
    sort(RawEvidence, Evidence).

maximum_delta_magnitude(Context, DeltaMagnitude, [DepthEvidence],
                        derivation(maximum_delta_magnitude,
                                   -2.5*log10(depth/(1-depth)))) :-
    measurement(Context, transit_depth, Depth, fraction, DepthEvidence),
    interval_subtract(interval(1.0, 1.0), Depth, OneMinusDepth),
    interval_divide(Depth, OneMinusDepth, RequiredFlux),
    interval_log10(RequiredFlux, LogFlux),
    interval_scale(LogFlux, -2.5, DeltaMagnitude).

derived_summary(Context, Derived) :-
    findall(derived(Name, Interval, Unit, Evidence, Formula),
            derived(Context, Name, Interval, Unit, Evidence, Formula),
            Derived).

derived(Context, radius_ratio, Value, dimensionless, Evidence, Formula) :-
    radius_ratio(Context, Value, Evidence, Formula).
derived(Context, companion_radius, Value, earth_radii, Evidence, Formula) :-
    companion_radius(Context, Value, Evidence, Formula).
derived(Context, semi_major_axis, Value, au, Evidence, Formula) :-
    semi_major_axis(Context, Value, Evidence, Formula).
derived(Context, scaled_semi_major_axis, Value, stellar_radii, Evidence, Formula) :-
    scaled_semi_major_axis(Context, Value, Evidence, Formula).
derived(Context, central_duration_upper, Value, hours, Evidence, Formula) :-
    central_transit_duration_upper(Context, Value, Evidence, Formula).
derived(Context, ingress_fraction, Value, dimensionless, Evidence, Formula) :-
    ingress_fraction(Context, Value, Evidence, Formula).
derived(Context, flat_duration, Value, hours, Evidence, Formula) :-
    flat_duration(Context, Value, Evidence, Formula).
derived(Context, impact_parameter, Value, dimensionless, Evidence, Formula) :-
    impact_parameter(Context, Value, Evidence, Formula).
derived(Context, transit_scaled_semi_major_axis, Value, stellar_radii, Evidence, Formula) :-
    transit_scaled_semi_major_axis(Context, Value, Evidence, Formula).
derived(Context, transit_stellar_density, Value, solar_density, Evidence, Formula) :-
    transit_stellar_density(Context, Value, Evidence, Formula).
derived(Context, catalog_stellar_density, Value, solar_density, Evidence, Formula) :-
    catalog_stellar_density(Context, Value, Evidence, Formula).
derived(Context, trapezoid_slope, Value, dimensionless, Evidence, Formula) :-
    trapezoid_shape(Context, shape(_, _, Value), Evidence, Formula).
derived(Context, maximum_blended_depth, Value, fraction, Evidence, Formula) :-
    maximum_blended_depth(Context, Value, Evidence, Formula).
derived(Context, predicted_centroid_shift, Value, arcsec, Evidence, Formula) :-
    predicted_centroid_shift(Context, Value, Evidence, Formula).

clip_unit_interval(interval(Low0, High0), interval(Low, High)) :-
    Low is max(-1.0, Low0),
    High is min(1.0, High0),
    Low =< High.

duration_sine_squared(DurationHours, PeriodDays, SineSquared) :-
    convert_interval(DurationHours, hours, days, DurationDays),
    Pi is pi,
    interval_scale(DurationDays, Pi, PiDuration),
    interval_divide(PiDuration, PeriodDays, Angle),
    interval_sin(Angle, Sine),
    interval_power(Sine, 2.0, SineSquared).
