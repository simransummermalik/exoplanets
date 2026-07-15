:- module(exoproof, [
    audit_target/2,
    audit_target/3,
    valid_planetary_solution/3,
    paper_transit_solution/3,
    fpp_from_evidence_factor/3,
    validation_occurrence_threshold/3,
    validate_target/2,
    validate_target/3,
    validate_target_and_write/3,
    validate_target_and_write/4,
    explain_fpp/2,
    explain_fpp/3,
    evidence_ablation/2,
    evidence_ablation/3,
    compare_samplers/2,
    compare_samplers/3,
    explain_rejection/3,
    minimum_repair/3,
    run_fault/3,
    available_target/3,
    known_fault/2,
    literature_source/6
]).

:- use_module(evidence/evidence).
:- use_module(evidence/certificates).
:- use_module(evidence/provenance).
:- use_module(evidence/literature).
:- use_module(physics/transit).
:- use_module(quantities/intervals).
:- use_module(statistics/morton2012, []).
:- use_module(validation/validate).
:- use_module(validation/explain_fpp).
:- use_module(validation/sampling_compare).

supported_hypothesis(transiting_planet).
supported_hypothesis(target_eclipsing_binary).
supported_hypothesis(hierarchical_eclipsing_binary).
supported_hypothesis(background_eclipsing_binary).
supported_hypothesis(background_transiting_planet).

audit_target(Target, Audit) :-
    audit_target(Target, [], Audit).

audit_target(Target, Faults,
        audit(target(Target, Label), faults(Faults), disposition(Disposition),
              reference(Reference), derived(Derived), certificates(Certificates),
              warnings(Warnings))) :-
    available_target(Target, Label, _),
    context(Target, Faults, Context),
    derived_summary(Context, Derived),
    findall(Certificate,
            ( supported_hypothesis(Hypothesis),
              hypothesis_certificate(Context, Hypothesis, Certificate)
            ),
            Certificates),
    reference_disposition(Target, Reference),
    overall_disposition(Certificates, Disposition),
    audit_warnings(Context, Derived, Warnings).

valid_planetary_solution(Target,
        orbit(period(Period), radius_earth(Radius), semi_major_axis_au(Axis)),
        proof(SupportIds)) :-
    context(Target, [], Context),
    hypothesis_certificate(Context, transiting_planet,
                           certificate(_, admissible, proof(SupportIds), _, _, _)),
    measurement(Context, period, Period, days, _),
    companion_radius(Context, Radius, _, _),
    semi_major_axis(Context, Axis, _, _),
    !.

paper_transit_solution(Target,
        seager_solution(radius_ratio(K), flat_duration_hours(Flat),
                        impact_parameter(Impact),
                        transit_scaled_semi_major_axis(ScaledAxis),
                        transit_stellar_density_solar(TransitDensity),
                        catalog_stellar_density_solar(CatalogDensity)),
        proof(citation(seager_mallen_ornelas_2003, equations(6, 7, 8, 9)),
              assumptions([circular_orbit, dark_companion,
                           planet_mass_negligible, single_unblended_star,
                           measurable_contact_times,
                           ingress_duration_means_one_ingress]),
              evidence(EvidenceIds))) :-
    context(Target, [], Context),
    radius_ratio(Context, K, RadiusEvidence, _),
    flat_duration(Context, Flat, FlatEvidence, _),
    impact_parameter(Context, Impact, ImpactEvidence, _),
    transit_scaled_semi_major_axis(Context, ScaledAxis, AxisEvidence, _),
    transit_stellar_density(Context, TransitDensity, DensityEvidence, _),
    catalog_stellar_density(Context, CatalogDensity, CatalogEvidence, _),
    append([RadiusEvidence, FlatEvidence, ImpactEvidence,
            AxisEvidence, DensityEvidence, CatalogEvidence], AllEvidence),
    evidence_ids(AllEvidence, EvidenceIds),
    !.

fpp_from_evidence_factor(PlanetEvidenceFactor, SpecificOccurrenceRate, FPP) :-
    morton2012:specific_occurrence_fpp(PlanetEvidenceFactor,
                                       SpecificOccurrenceRate, FPP).

validation_occurrence_threshold(PlanetEvidenceFactor, ValidationFPP,
                                RequiredSpecificOccurrence) :-
    morton2012:validation_specific_occurrence(PlanetEvidenceFactor,
                                              ValidationFPP,
                                              RequiredSpecificOccurrence).

explain_rejection(Target, Hypothesis, Core) :-
    supported_hypothesis(Hypothesis),
    context(Target, [], Context),
    hypothesis_certificate(Context, Hypothesis,
                           certificate(_, rejected, _, Core, _, _)).

minimum_repair(Target, Hypothesis, Repair) :-
    explain_rejection(Target, Hypothesis, core(Id, _, Detail)),
    repair_for(Id, Detail, Repair).

run_fault(Target, Fault,
        fault_report(Target, Fault,
                     baseline_disposition(BaselineDisposition),
                     faulted_disposition(FaultedDisposition),
                     FirstDivergence)) :-
    known_fault(Fault, _),
    audit_target(Target, [], Baseline),
    audit_target(Target, [Fault], Faulted),
    audit_disposition(Baseline, BaselineDisposition),
    audit_disposition(Faulted, FaultedDisposition),
    audit_trace(Baseline, BaselineTrace),
    audit_trace(Faulted, FaultedTrace),
    first_divergence(BaselineTrace, FaultedTrace, FirstDivergence).

overall_disposition(Certificates, false_positive_supported) :-
    certificate_status(Certificates, transiting_planet, rejected),
    certificate_status(Certificates, target_eclipsing_binary, admissible),
    !.
overall_disposition(Certificates, planet_rejected) :-
    certificate_status(Certificates, transiting_planet, rejected),
    !.
overall_disposition(Certificates, validated_within_bounded_model) :-
    certificate_status(Certificates, transiting_planet, admissible),
    forall((member(certificate(H, _, _, _, _, _), Certificates),
            H \= transiting_planet),
           certificate_status(Certificates, H, rejected)),
    !.
overall_disposition(Certificates, planet_admissible_alternatives_open) :-
    certificate_status(Certificates, transiting_planet, admissible),
    !.
overall_disposition(_, unresolved).

certificate_status(Certificates, Hypothesis, Status) :-
    member(certificate(Hypothesis, Status, _, _, _, _), Certificates).

audit_warnings(Context, Derived, Warnings) :-
    findall(Warning, audit_warning(Context, Derived, Warning), Raw),
    sort(Raw, Warnings).

audit_warning(Context, _, fixture_evidence_present) :-
    measurement(Context, _, _, _, evidence(_, Source, _, _)),
    evidence_source(Source, source(exoproof_fixture, _, _, _)).
audit_warning(Context, Derived,
        reference_radius_disjoint(derived(DerivedRadius), reference(ReferenceRadius),
                                  reference_evidence(ReferenceEvidence))) :-
    member(derived(companion_radius, DerivedRadius, earth_radii, _, _), Derived),
    measurement(Context, reference_planet_radius, ReferenceRadius, earth_radii,
                ReferenceEvidence),
    interval_disjoint(DerivedRadius, ReferenceRadius).

repair_for(centroid_motion_exceeds_limit,
           interval_constraint(predicted_centroid_shift, interval(PredictedLow, _), _),
           change(centroid_shift_limit, at_least(PredictedLow), arcsec)).
repair_for(contaminant_too_faint,
           interval_constraint(_, _, observed_depth(_)),
           change(contaminant_delta_magnitude, make_brighter_than_depth_limit,
                  magnitude)).
repair_for(radius_exceeds_planet_model,
           interval_constraint(companion_radius, Radius, allowed(_, Maximum)),
           change(stellar_radius_or_transit_depth,
                  make_companion_radius_intersect(interval(0.0, Maximum), Radius),
                  earth_radii)).
repair_for(shallow_nongrazing_stellar_companion_impossible,
           joint_constraint(_, _, minimum_stellar_radius(Minimum)),
           alternative([change(ingress_fraction, at_least(0.20), dimensionless),
                        change(companion_radius, at_least(Minimum), earth_radii)])).
repair_for(odd_even_inconsistent, _,
           change(odd_even_significance, below(3.0), sigma)).
repair_for(bright_secondary_eclipse, _,
           change(secondary_eclipse_depth, at_most(0.005), fraction)).
repair_for(duration_exceeds_geometry, _,
           change(transit_duration_or_orbit_model,
                  restore_geometric_overlap, hours)).

audit_disposition(audit(_, _, disposition(Disposition), _, _, _, _), Disposition).

audit_trace(audit(_, _, _, _, derived(Derived), certificates(Certificates), _), Trace) :-
    findall(certificate(Hypothesis, Status, Findings),
            member(certificate(Hypothesis, Status, _, _, _, findings(Findings)),
                   Certificates),
            CertificateTrace),
    findall(derived(Name, Interval),
            member(derived(Name, Interval, _, _, _), Derived),
            DerivedTrace),
    append(CertificateTrace, DerivedTrace, Trace).

first_divergence([Before|_], [After|_],
                 first_divergence(before(Before), after(After))) :-
    Before \== After,
    !.
first_divergence([_|BeforeRest], [_|AfterRest], Divergence) :-
    !,
    first_divergence(BeforeRest, AfterRest, Divergence).
first_divergence([], [], no_divergence).
first_divergence(BeforeRest, AfterRest,
                 first_divergence(before(BeforeRest), after(AfterRest))).
