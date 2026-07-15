:- module(demo_corpus, [
    target/3,
    observation/6,
    source/5,
    reference_disposition/2
]).

/** <module> Pinned milestone-zero corpus

The two named planets contain NASA Exoplanet Archive composite parameters
retrieved on 2026-07-14.  Follow-up vetting fields bearing a scenario source
are explicit fixtures, never represented as archive measurements.
*/

target(kepler_10_b, 'Kepler-10 b', archive_plus_scenario).
target(wasp_12_b, 'WASP-12 b', archive_plus_scenario).
target(synthetic_eb_1, 'Synthetic eclipsing binary 1', synthetic).
target(ambiguous_1, 'Synthetic ambiguous candidate 1', synthetic).

reference_disposition(kepler_10_b, confirmed_planet).
reference_disposition(wasp_12_b, confirmed_planet).
reference_disposition(synthetic_eb_1, false_positive).
reference_disposition(ambiguous_1, intentionally_unresolved).

source(nasa_pscomppars_20260714,
       nasa_exoplanet_archive,
       'Planetary Systems Composite Parameters (pscomppars)',
       'https://exoplanetarchive.ipac.caltech.edu/TAP/sync',
       date(2026, 7, 14)).
source(scenario_kepler_10_b_v1,
       exoproof_fixture,
       'Synthetic vetting evidence for engine behavior; not an observation of Kepler-10 b',
       'corpus/manifests/demo-corpus.json',
       date(2026, 7, 14)).
source(scenario_wasp_12_b_v1,
       exoproof_fixture,
       'Synthetic vetting evidence for engine behavior; not an observation of WASP-12 b',
       'corpus/manifests/demo-corpus.json',
       date(2026, 7, 14)).
source(synthetic_benchmark_v1,
       exoproof_fixture,
       'Purpose-built regression fixture',
       'corpus/manifests/demo-corpus.json',
       date(2026, 7, 14)).

observation(kepler_10_b, k10_period, period,
            interval(0.8374905, 0.8374909), days, nasa_pscomppars_20260714).
observation(kepler_10_b, k10_depth, transit_depth,
            interval(0.01908, 0.01930), percent, nasa_pscomppars_20260714).
observation(kepler_10_b, k10_duration, transit_duration,
            interval(1.8074, 1.8174), hours, nasa_pscomppars_20260714).
observation(kepler_10_b, k10_stellar_radius, stellar_radius,
            interval(1.056, 1.074), solar_radii, nasa_pscomppars_20260714).
observation(kepler_10_b, k10_stellar_mass, stellar_mass,
            interval(0.889, 0.931), solar_masses, nasa_pscomppars_20260714).
observation(kepler_10_b, k10_reference_radius, reference_planet_radius,
            interval(1.45, 1.50), earth_radii, nasa_pscomppars_20260714).
observation(kepler_10_b, k10_ingress_fixture, ingress_duration,
            interval(0.02, 0.035), hours, scenario_kepler_10_b_v1).
observation(kepler_10_b, k10_odd_even_fixture, odd_even_significance,
            interval(0.0, 0.8), sigma, scenario_kepler_10_b_v1).
observation(kepler_10_b, k10_secondary_fixture, secondary_eclipse_limit,
            interval(0.0, 0.00003), fraction, scenario_kepler_10_b_v1).
observation(kepler_10_b, k10_centroid_fixture, centroid_shift_limit,
            interval(0.0, 0.00002), arcsec, scenario_kepler_10_b_v1).
observation(kepler_10_b, k10_separation_fixture, contaminant_separation,
            interval(4.8, 5.2), arcsec, scenario_kepler_10_b_v1).
observation(kepler_10_b, k10_delta_mag_fixture, contaminant_delta_magnitude,
            interval(8.0, 8.2), magnitude, scenario_kepler_10_b_v1).

observation(wasp_12_b, w12_period, period,
            interval(1.091418883, 1.091418919), days, nasa_pscomppars_20260714).
observation(wasp_12_b, w12_depth, transit_depth,
            interval(1.53390012, 1.54165830), percent, nasa_pscomppars_20260714).
observation(wasp_12_b, w12_duration, transit_duration,
            interval(2.9967, 3.0053), hours, nasa_pscomppars_20260714).
observation(wasp_12_b, w12_stellar_radius, stellar_radius,
            interval(1.672, 1.709), solar_radii, nasa_pscomppars_20260714).
observation(wasp_12_b, w12_stellar_mass, stellar_mass,
            interval(1.307, 1.351), solar_masses, nasa_pscomppars_20260714).
observation(wasp_12_b, w12_reference_radius, reference_planet_radius,
            interval(21.05046576, 23.01203738), earth_radii, nasa_pscomppars_20260714).
observation(wasp_12_b, w12_ingress_fixture, ingress_duration,
            interval(0.28, 0.38), hours, scenario_wasp_12_b_v1).
observation(wasp_12_b, w12_odd_even_fixture, odd_even_significance,
            interval(0.0, 0.6), sigma, scenario_wasp_12_b_v1).
observation(wasp_12_b, w12_secondary_fixture, secondary_eclipse_limit,
            interval(0.0, 0.002), fraction, scenario_wasp_12_b_v1).

observation(synthetic_eb_1, seb_period, period,
            interval(3.999, 4.001), days, synthetic_benchmark_v1).
observation(synthetic_eb_1, seb_depth, transit_depth,
            interval(0.035, 0.045), fraction, synthetic_benchmark_v1).
observation(synthetic_eb_1, seb_duration, transit_duration,
            interval(3.5, 3.7), hours, synthetic_benchmark_v1).
observation(synthetic_eb_1, seb_ingress, ingress_duration,
            interval(1.0, 1.2), hours, synthetic_benchmark_v1).
observation(synthetic_eb_1, seb_stellar_radius, stellar_radius,
            interval(0.98, 1.02), solar_radii, synthetic_benchmark_v1).
observation(synthetic_eb_1, seb_stellar_mass, stellar_mass,
            interval(0.95, 1.05), solar_masses, synthetic_benchmark_v1).
observation(synthetic_eb_1, seb_odd_even, odd_even_significance,
            interval(6.0, 8.0), sigma, synthetic_benchmark_v1).
observation(synthetic_eb_1, seb_secondary, secondary_eclipse_depth,
            interval(0.015, 0.025), fraction, synthetic_benchmark_v1).

observation(ambiguous_1, amb_period, period,
            interval(12.74, 12.76), days, synthetic_benchmark_v1).
observation(ambiguous_1, amb_depth, transit_depth,
            interval(0.00055, 0.00065), fraction, synthetic_benchmark_v1).
observation(ambiguous_1, amb_duration, transit_duration,
            interval(2.4, 2.7), hours, synthetic_benchmark_v1).
observation(ambiguous_1, amb_ingress, ingress_duration,
            interval(0.12, 0.20), hours, synthetic_benchmark_v1).
observation(ambiguous_1, amb_stellar_radius, stellar_radius,
            interval(0.68, 0.72), solar_radii, synthetic_benchmark_v1).
observation(ambiguous_1, amb_stellar_mass, stellar_mass,
            interval(0.65, 0.75), solar_masses, synthetic_benchmark_v1).
observation(ambiguous_1, amb_odd_even, odd_even_significance,
            interval(0.0, 1.2), sigma, synthetic_benchmark_v1).
