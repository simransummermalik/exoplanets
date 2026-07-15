:- module(units, [
    convert_interval/4,
    canonical_unit/2,
    unit_dimension/2,
    physical_constant/2
]).

:- use_module(intervals).

canonical_unit(period, days).
canonical_unit(transit_depth, fraction).
canonical_unit(transit_duration, hours).
canonical_unit(ingress_duration, hours).
canonical_unit(stellar_radius, solar_radii).
canonical_unit(stellar_mass, solar_masses).
canonical_unit(reference_planet_radius, earth_radii).
canonical_unit(odd_even_significance, sigma).
canonical_unit(secondary_eclipse_depth, fraction).
canonical_unit(secondary_eclipse_limit, fraction).
canonical_unit(centroid_shift_limit, arcsec).
canonical_unit(contaminant_separation, arcsec).
canonical_unit(contaminant_delta_magnitude, magnitude).

unit_dimension(days, time).
unit_dimension(hours, time).
unit_dimension(fraction, dimensionless).
unit_dimension(percent, dimensionless).
unit_dimension(ppm, dimensionless).
unit_dimension(solar_radii, length).
unit_dimension(earth_radii, length).
unit_dimension(au, length).
unit_dimension(solar_masses, mass).
unit_dimension(sigma, dimensionless).
unit_dimension(arcsec, angle).
unit_dimension(magnitude, logarithmic_flux_ratio).

physical_constant(earth_radii_per_solar_radius, 109.07637070600963).
physical_constant(solar_radii_per_au, 215.03215567054764).
physical_constant(days_per_julian_year, 365.25).
physical_constant(minimum_stellar_radius_earth, 8.72610965648077).
physical_constant(generous_planet_radius_upper_earth, 30.0).

convert_interval(Interval, Unit, Unit, Interval) :-
    !.
convert_interval(Interval, From, To, Converted) :-
    conversion_factor(From, To, Factor),
    interval_scale(Interval, Factor, Converted).

conversion_factor(hours, days, 0.041666666666666664).
conversion_factor(days, hours, 24.0).
conversion_factor(percent, fraction, 0.01).
conversion_factor(ppm, fraction, 0.000001).
conversion_factor(solar_radii, earth_radii, Factor) :-
    physical_constant(earth_radii_per_solar_radius, Factor).
conversion_factor(au, solar_radii, Factor) :-
    physical_constant(solar_radii_per_au, Factor).
conversion_factor(solar_radii, au, Factor) :-
    physical_constant(solar_radii_per_au, Inverse),
    Factor is 1.0 / Inverse.

