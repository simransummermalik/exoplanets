:- module(population_corpus, [target_population_input/2]).

/** <module> Target-level inputs not present in the transit demonstrator

The stellar position, age, metallicity, distance and Kepler magnitude are from
the NASA Exoplanet Archive pscomppars row retrieved on 2026-07-14.  The
confusion radius and occurrence rate are declared model settings, not measured
properties of Kepler-10 b.
*/

target_population_input(kepler_10_b,
    target_input(
        coordinates_icrs(285.6792980, 50.2414842),
        age_gyr(10.6000, plus_minus(1.5, 1.3)),
        metallicity_dex(-0.1500, plus_minus(0.04, 0.04)),
        distance_pc(185.506, plus_minus(0.811, 0.805)),
        kepler_mag(10.961),
        confusion_radius_arcsec(2.0),
        specific_planet_occurrence(0.01),
        provenance(nasa_pscomppars_20260714,
                   query_fields([ra, dec, sy_kepmag, st_age, st_met, sy_dist])))).

