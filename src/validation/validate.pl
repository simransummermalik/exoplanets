:- module(target_validation, [
    validate_target/2,
    validate_target/3,
    validate_target_and_write/3,
    validate_target_and_write/4
]).

:- use_module(library(filesex)).
:- use_module(library(json)).
:- use_module(library(option)).
:- use_module('../statistics/morton2012').
:- use_module('../population/generator').
:- use_module('../../corpus/population').

:- prolog_load_context(directory, Here),
   absolute_file_name('../..', Root, [relative_to(Here), file_type(directory)]),
   asserta(repository_root(Root)).

/** <module> Adaptive target-specific Morton population validation

The numerical output is a research-preview diagnostic.  The status is kept
separate from the FPP: known fixture evidence and demographic approximations
machine-enforce an unresolved certificate even when independent draws agree.
*/

validate_target(Target, Report) :-
    validate_target(Target, [], Report).

validate_target(Target, Options, Report) :-
    (   population_corpus:target_population_input(Target, Input)
    ->  option(excluded_evidence(Excluded), Options, []),
        EvidencePolicy = evidence_policy(exclude(Excluded)),
        (   required_evidence_excluded(Excluded, Missing, Dependency)
        ->  Report = validation_report(
                target(Target), status(unresolved_evidence_ablation),
                reason(required_evidence_removed(Missing, Dependency)),
                fpp(unavailable), convergence(not_run), scenarios([]),
                model_boundaries([model_collapse]))
        ;   option(seeds(Seeds), Options, [101, 211, 307, 401]),
        option(sample_schedule(Schedule), Options, [250, 500, 1000, 2000]),
        option(fpp_tolerance(Tolerance), Options, 1.0e-4),
        option(min_effective_samples(MinESS), Options, 20.0),
        option(scenario_relative_tolerance(ScenarioTolerance), Options, 0.75),
        option(sampler(Sampler), Options, naive),
        option(max_normalized_weight_share(MaxWeightShare), Options, 0.05),
        option(min_raw_weight_fraction(MinRawWeightFraction), Options, 0.20),
        validate_options(Seeds, Schedule, Tolerance, MinESS, Sampler,
                         MaxWeightShare, MinRawWeightFraction),
        observed_signal_shape(Target, EvidencePolicy, Observed, Bandwidth),
        adaptive_population_run(Schedule, Target, Seeds, Input, EvidencePolicy, Sampler,
                                Observed, Bandwidth, Tolerance, MinESS,
                                ScenarioTolerance, MaxWeightShare,
                                MinRawWeightFraction, Run),
        assemble_report(Target, Seeds, Schedule, Input, EvidencePolicy,
                        Sampler, Observed, Bandwidth, Run, Report)
        )
    ;   Report = validation_report(
            target(Target), status(unresolved_unsupported_target),
            reason(no_pinned_population_inputs),
            fpp(unavailable), convergence(not_run), scenarios([]),
            model_boundaries([unsupported_target]))
    ).

validate_target_and_write(Target, Report, RelativeCertificatePath) :-
    validate_target_and_write(Target, [], Report, RelativeCertificatePath).

validate_target_and_write(Target, Options, Report, RelativeCertificatePath) :-
    validate_target(Target, Options, Report),
    option(sampler(Sampler), Options, naive),
    artifact_paths(Target, Sampler, Directory, CertificatePath, PopulationPath,
                   RelativeCertificatePath),
    make_directory_path(Directory),
    report_json(Report, PopulationPath, CertificateJSON, PopulationJSON),
    write_json(CertificatePath, CertificateJSON),
    write_json(PopulationPath, PopulationJSON).

validate_options(Seeds, Schedule, Tolerance, MinESS, Sampler,
                 MaxWeightShare, MinRawWeightFraction) :-
    must_be(list, Seeds), Seeds \= [], maplist(must_be(integer), Seeds),
    must_be(list, Schedule), Schedule \= [], maplist(positive_integer, Schedule),
    must_be(number, Tolerance), Tolerance > 0.0,
    must_be(number, MinESS), MinESS >= 0.0,
    (   memberchk(Sampler, [naive, stratified_importance])
    ->  true
    ;   throw(error(domain_error(population_sampler, Sampler), _))
    ),
    must_be(number, MaxWeightShare),
    MaxWeightShare > 0.0, MaxWeightShare =< 1.0,
    must_be(number, MinRawWeightFraction),
    MinRawWeightFraction >= 0.0, MinRawWeightFraction =< 1.0.

required_evidence_excluded(Excluded, Evidence, Dependency) :-
    population_evidence_items(Items),
    member(evidence_item(Evidence, required, Dependency), Items),
    memberchk(Evidence, Excluded),
    !.

positive_integer(Value) :-
    must_be(integer, Value),
    Value > 0.

adaptive_population_run([Count|Counts], Target, Seeds, Input, EvidencePolicy, Sampler,
                        Observed, Bandwidth, Tolerance, MinESS,
                        ScenarioTolerance, MaxWeightShare,
                        MinRawWeightFraction, Run) :-
    maplist(score_seed(Target, Count, Input, EvidencePolicy, Sampler,
                       Observed, Bandwidth),
            Seeds, Results),
    convergence_diagnostics(Count, Results, Tolerance, MinESS, ScenarioTolerance,
                            MaxWeightShare, MinRawWeightFraction, Diagnostics),
    Diagnostics = convergence_diagnostics(converged(Converged), _, _, _, _, _, _),
    (   Converged == true
    ->  Run = population_run(sample_count(Count), Results, Diagnostics)
    ;   Counts = []
    ->  Run = population_run(sample_count(Count), Results, Diagnostics)
    ;   adaptive_population_run(Counts, Target, Seeds, Input, EvidencePolicy, Sampler,
                                Observed, Bandwidth, Tolerance, MinESS,
                                ScenarioTolerance, MaxWeightShare,
                                MinRawWeightFraction, Run)
    ).

score_seed(Target, Count, Input, EvidencePolicy, Sampler, Observed, Bandwidth, Seed,
           seed_result(seed(Seed), fpp(FPP), planet_evidence_factor(Factor),
                       specific_occurrence_rate(Rate), scored(Scored),
                       effective_samples(TotalESS))) :-
    scenario_names(Scenarios),
    maplist(score_scenario(Target, Count, Seed, EvidencePolicy, Sampler,
                           Observed, Bandwidth),
            Scenarios, Scored),
    findall(Score, member(scenario_score(_, Score, _), Scored), Scores),
    Input = target_input(_, _, _, _, _, _, specific_planet_occurrence(Rate), _),
    (   catch(morton_fpp(Scores, Rate, FPP0, Factor0, _), _, fail)
    ->  FPP = FPP0, Factor = Factor0
    ;   FPP = unavailable, Factor = unavailable
    ),
    findall(ESS,
            ( member(scenario_score(_, _, Proof), Scored), proof_ess(Proof, ESS) ),
            ESSValues),
    sum_list(ESSValues, TotalESS).

score_scenario(Target, Count, Seed, EvidencePolicy, Sampler,
               Observed, Bandwidth, Scenario,
               scenario_score(Scenario, Score, Proof)) :-
    generated_population(Target, Scenario, Count, Seed, EvidencePolicy, Sampler,
                         RichPopulation),
    morton_population(RichPopulation, Population),
    scenario_existence_probability(Target, Scenario, Existence),
    representative_population_score(Scenario, Existence, Population,
                                    Observed, Bandwidth, Score, Proof).

proof_ess(
    proof(_, _, _, _,
          likelihood(proof(_, _, _, effective_sample_size(ESS), _))), ESS).

proof_importance(
    proof(_, _, _, _,
          likelihood(proof(_,
              approximation(_, importance_diagnostics(
                  raw_weight_effective_sample_size(RawESS),
                  maximum_normalized_weight(MaxWeight),
                  weight_coefficient_of_variation(CV))), _, _, _))),
    RawESS, MaxWeight, CV).

convergence_diagnostics(Count, Results, Tolerance, MinESS, ScenarioTolerance,
        MaxAllowedWeightShare, MinRawWeightFraction,
        convergence_diagnostics(converged(Converged),
                                fpp_interval(MinFPP, MaxFPP),
                                maximum_fpp_deviation(MaxDeviation),
                                minimum_seed_effective_samples(MinimumESS),
                                minimum_scenario_effective_samples(MinimumScenarioESS),
                                importance_weight_gate(
                                    minimum_raw_weight_ess(MinimumRawWeightESS),
                                    maximum_normalized_weight(MaximumWeightShare)),
                                scenario_seed_max_relative_deviation(MaxScenarioDeviation))) :-
    findall(FPP,
            member(seed_result(_, fpp(FPP), _, _, _, _), Results),
            FPPValues),
    include(number, FPPValues, NumericFPPs),
    length(FPPValues, Required),
    length(NumericFPPs, Available),
    (   NumericFPPs = []
    ->  MinFPP = unavailable, MaxFPP = unavailable,
        MaxDeviation = unavailable, FPPAgreement = false
    ;   min_list(NumericFPPs, MinFPP),
        max_list(NumericFPPs, MaxFPP),
        mean(NumericFPPs, MeanFPP),
        findall(Deviation,
                ( member(Value, NumericFPPs), Deviation is abs(Value - MeanFPP) ),
                Deviations),
        max_list(Deviations, MaxDeviation),
        (Available =:= Required, MaxDeviation =< Tolerance
        -> FPPAgreement = true ; FPPAgreement = false)
    ),
    findall(ESS, member(seed_result(_, _, _, _, _, effective_samples(ESS)), Results),
            SeedESSValues),
    min_list(SeedESSValues, MinimumESS),
    findall(ScenarioESS,
            ( member(seed_result(_, _, _, _, scored(Scored0), _), Results),
              member(scenario_score(_, _, ScenarioProof), Scored0),
              proof_ess(ScenarioProof, ScenarioESS) ),
            ScenarioESSValues),
    min_list(ScenarioESSValues, MinimumScenarioESS),
    findall(RawESS-MaxWeight,
            ( member(seed_result(_, _, _, _, scored(Scored1), _), Results),
              member(scenario_score(_, _, ImportanceProof), Scored1),
              proof_importance(ImportanceProof, RawESS, MaxWeight, _) ),
            ImportanceValues),
    findall(Raw, member(Raw-_, ImportanceValues), RawESSValues),
    findall(MaxW, member(_-MaxW, ImportanceValues), MaxWeightValues),
    min_list(RawESSValues, MinimumRawWeightESS),
    max_list(MaxWeightValues, MaximumWeightShare),
    RequiredRawWeightESS is Count * MinRawWeightFraction,
    scenario_seed_agreement(Results, MaxScenarioDeviation),
    (   FPPAgreement == true,
        MinimumESS >= MinESS,
        MinimumScenarioESS >= MinESS,
        MinimumRawWeightESS >= RequiredRawWeightESS,
        MaximumWeightShare =< MaxAllowedWeightShare,
        MaxScenarioDeviation =< ScenarioTolerance
    ->  Converged = true
    ;   Converged = false
    ).

scenario_seed_agreement(Results, Maximum) :-
    scenario_names(Scenarios),
    findall(Relative,
            ( member(Scenario, Scenarios),
              scenario_relative_deviation(Results, Scenario, Relative)
            ), Relatives),
    max_list(Relatives, Maximum).

scenario_relative_deviation(Results, Scenario, Relative) :-
    findall(Contribution,
            ( member(seed_result(_, _, _, _, scored(Scored), _), Results),
              member(scenario_score(Scenario,
                    score(_, _, _, contribution(Contribution)), _), Scored)
            ), Contributions),
    mean(Contributions, Mean),
    min_list(Contributions, Minimum),
    max_list(Contributions, Maximum),
    Scale is max(1.0e-300, abs(Mean)),
    Relative is (Maximum - Minimum) / Scale.

assemble_report(Target, Seeds, Schedule, Input, EvidencePolicy, Sampler,
        Observed, Bandwidth,
        population_run(sample_count(Count), Results, Diagnostics),
        validation_report(
            target(Target), status(unresolved_model_boundary),
            fpp(mean(MeanFPP), interval(MinFPP, MaxFPP)),
            planet_evidence_factor(mean(MeanFactor)),
            sampling(per_scenario_per_seed(Count), independent_seeds(Seeds),
                     adaptive_schedule(Schedule), sampler(Sampler)),
            Diagnostics, scenarios(Summaries), observed_shape(Observed, Bandwidth),
            population_inputs(Input, Sources, EvidencePolicy),
            model_boundaries(Boundaries))) :-
    findall(FPP, (member(seed_result(_, fpp(FPP), _, _, _, _), Results), number(FPP)),
            FPPs),
    safe_mean(FPPs, MeanFPP),
    findall(Factor,
            ( member(seed_result(_, _, planet_evidence_factor(Factor), _, _, _), Results),
              number(Factor) ), Factors),
    safe_mean(Factors, MeanFactor),
    Diagnostics = convergence_diagnostics(_, fpp_interval(MinFPP, MaxFPP),
                                          _, _, _, _, _),
    scenario_names(Scenarios),
    maplist(summarize_scenario(Results, Count, Seeds, Sampler), Scenarios, Summaries),
    population_sources(Target, Sources),
    model_boundaries(Sampler, Boundaries).

summarize_scenario(Results, Count, Seeds, Sampler, Scenario,
        scenario_summary(Scenario, evidence(mean(Mean), interval(Minimum, Maximum)),
                         prior_mean(PriorMean), likelihood_mean(LikelihoodMean),
                         effective_samples_mean(ESSMean),
                         appropriate_fraction_mean(AppropriateMean),
                         importance_diagnostics(raw_weight_ess_mean(RawESSMean),
                                                maximum_normalized_weight(MaxWeight),
                                                weight_cv_mean(CVMean)),
                         population_reference(generator(exoproof_population_v2),
                                              sampler(Sampler),
                                              seeds(Seeds), samples_per_seed(Count)))) :-
    findall(value(Contribution, Prior, Likelihood, ESS, Appropriate,
                  RawESS, WeightMax, CV),
            ( member(seed_result(_, _, _, _, scored(Scored), _), Results),
              member(scenario_score(Scenario,
                    score(_, prior(Prior), likelihood(Likelihood),
                          contribution(Contribution)), Proof), Scored),
              proof_ess(Proof, ESS),
              proof_importance(Proof, RawESS, WeightMax, CV),
              Proof = proof(_, _, appropriate_fraction(Appropriate), _, _)
            ), Values),
    findall(V, member(value(V,_,_,_,_,_,_,_), Values), Contributions),
    findall(V, member(value(_,V,_,_,_,_,_,_), Values), Priors),
    findall(V, member(value(_,_,V,_,_,_,_,_), Values), Likelihoods),
    findall(V, member(value(_,_,_,V,_,_,_,_), Values), ESSValues),
    findall(V, member(value(_,_,_,_,V,_,_,_), Values), AppropriateValues),
    findall(V, member(value(_,_,_,_,_,V,_,_), Values), RawESSValues),
    findall(V, member(value(_,_,_,_,_,_,V,_), Values), MaxWeightValues),
    findall(V, member(value(_,_,_,_,_,_,_,V), Values), CVValues),
    mean(Contributions, Mean), min_list(Contributions, Minimum),
    max_list(Contributions, Maximum), mean(Priors, PriorMean),
    mean(Likelihoods, LikelihoodMean), mean(ESSValues, ESSMean),
    mean(AppropriateValues, AppropriateMean), mean(RawESSValues, RawESSMean),
    max_list(MaxWeightValues, MaxWeight), mean(CVValues, CVMean).

model_boundaries(Sampler, Boundaries) :-
    base_model_boundaries(Base),
    sampler_boundaries(Sampler, SamplerBoundaries),
    append(Base, SamplerBoundaries, Boundaries).

base_model_boundaries([
    synthetic_ingress_secondary_centroid_evidence,
    no_raw_light_curve_posterior,
    no_target_nearby_source_catalog,
    diagonal_gaussian_kde_approximation,
    declared_uncalibrated_binary_and_planet_demographics,
    mist_nearest_grid_mapping_for_companions,
    one_pinned_trilegal_field_realization,
    field_companions_use_target_mist_isochrone
]).

sampler_boundaries(naive, [naive_rare_event_sampler_baseline]).
sampler_boundaries(stratified_importance,
                   [research_preview_importance_proposal,
                    importance_weight_degeneracy_gate_required]).

safe_mean([], unavailable).
safe_mean(Values, Mean) :- Values \= [], mean(Values, Mean).

mean(Values, Mean) :-
    sum_list(Values, Sum),
    length(Values, Count),
    Count > 0,
    Mean is Sum / Count.

artifact_paths(Target, Sampler, Directory, Certificate, Population, Relative) :-
    repository_root(Root),
    format(atom(RelativeDirectory), 'artifacts/~w', [Target]),
    directory_file_path(Root, RelativeDirectory, Directory),
    artifact_filenames(Sampler, CertificateFile, PopulationFile),
    directory_file_path(Directory, CertificateFile, Certificate),
    directory_file_path(Directory, PopulationFile, Population),
    format(atom(Relative), '~w/~w', [RelativeDirectory, CertificateFile]).

artifact_filenames(naive, 'validation-certificate.json', 'population-summary.json') :- !.
artifact_filenames(Sampler, Certificate, Population) :-
    format(atom(Certificate), 'validation-certificate-~w.json', [Sampler]),
    format(atom(Population), 'population-summary-~w.json', [Sampler]).

write_json(Path, Dict) :-
    setup_call_cleanup(
        open(Path, write, Stream, [encoding(utf8)]),
        json_write_dict(Stream, Dict, [width(100)]),
        close(Stream)).

report_json(
    validation_report(target(Target), status(Status),
                      fpp(mean(MeanFPP), interval(MinFPP, MaxFPP)),
                      planet_evidence_factor(mean(MeanFactor)),
                      sampling(per_scenario_per_seed(Count), independent_seeds(Seeds),
                               adaptive_schedule(Schedule), sampler(Sampler)),
                      convergence_diagnostics(converged(Converged), _,
                          maximum_fpp_deviation(MaxDeviation),
                          minimum_seed_effective_samples(MinESS),
                          minimum_scenario_effective_samples(MinScenarioESS),
                          importance_weight_gate(
                              minimum_raw_weight_ess(MinRawWeightESS),
                              maximum_normalized_weight(MaxWeightShare)),
                          scenario_seed_max_relative_deviation(MaxScenarioDeviation)),
                      scenarios(Summaries), observed_shape(Observed, Bandwidth),
                      population_inputs(Input, Sources, EvidencePolicy),
                      model_boundaries(Boundaries)),
    PopulationPath,
    _{schema_version:"exoproof-validation-v2", target:Target, status:Status,
      fpp:_{mean:MeanFPP, minimum:MinFPP, maximum:MaxFPP},
      planet_evidence_factor:MeanFactor,
      convergence:_{converged:Converged, maximum_fpp_deviation:MaxDeviation,
                    minimum_seed_effective_samples:MinESS,
                    minimum_scenario_effective_samples:MinScenarioESS,
                    minimum_raw_weight_ess:MinRawWeightESS,
                    maximum_normalized_weight:MaxWeightShare,
                    scenario_seed_max_relative_deviation:MaxScenarioDeviation,
                    sampler:Sampler, seeds:Seeds,
                    samples_per_scenario_per_seed:Count},
      scenarios:ScenarioJSON, population_manifest:PopulationFile,
      input_hashes:InputHashes,
      evidence_policy:EvidencePolicyString,
      model_boundaries:BoundaryStrings,
      interpretation:"Research-preview FPP; not a statistical validation certificate."},
    _{schema_version:"exoproof-populations-v2", target:Target,
      generator:"exoproof_population_v2", sampler:Sampler,
      deterministic_seeds:Seeds,
      samples_per_scenario_per_seed:Count, adaptive_schedule:Schedule,
      scenarios:ScenarioJSON, input_hashes:InputHashes,
      evidence_policy:EvidencePolicyString,
      observed_shape:ObservedString, bandwidth:BandwidthString,
      target_input:InputString, sources:SourcesString}) :-
    maplist(summary_json, Summaries, ScenarioJSON),
    maplist(atom_string, Boundaries, BoundaryStrings),
    file_base_name(PopulationPath, PopulationFile),
    term_string(Observed, ObservedString),
    term_string(Bandwidth, BandwidthString),
    term_string(Input, InputString),
    term_string(Sources, SourcesString),
    term_string(EvidencePolicy, EvidencePolicyString),
    source_hashes(Sources, InputHashes).

report_json(
    validation_report(target(Target), status(Status), reason(Reason), _, _, _, _),
    PopulationPath,
    _{schema_version:"exoproof-validation-v2", target:Target, status:Status,
      reason:ReasonString, fpp:null, population_manifest:PopulationFile},
    _{schema_version:"exoproof-populations-v2", target:Target, scenarios:[]}) :-
    term_string(Reason, ReasonString),
    file_base_name(PopulationPath, PopulationFile).

summary_json(
    scenario_summary(Scenario, evidence(mean(Mean), interval(Minimum, Maximum)),
                     prior_mean(Prior), likelihood_mean(Likelihood),
                     effective_samples_mean(ESS),
                     appropriate_fraction_mean(Appropriate),
                     importance_diagnostics(raw_weight_ess_mean(RawESS),
                                            maximum_normalized_weight(MaxWeight),
                                            weight_cv_mean(WeightCV)),
                     population_reference(generator(Generator), sampler(Sampler),
                                          seeds(Seeds),
                                          samples_per_seed(Count))),
    _{scenario:Scenario, evidence_mean:Mean, evidence_minimum:Minimum,
      evidence_maximum:Maximum, prior_mean:Prior, likelihood_mean:Likelihood,
      effective_samples_mean:ESS, appropriate_fraction_mean:Appropriate,
      importance_weights:_{raw_weight_ess_mean:RawESS,
                           maximum_normalized_weight:MaxWeight,
                           coefficient_of_variation_mean:WeightCV},
      population:_{generator:Generator, sampler:Sampler,
                   seeds:Seeds, samples_per_seed:Count}}).

source_hashes(
    sources(mist(_, _, _, _, _, file(MistFile), sha256(MistHash)),
            trilegal(_, _, _, _, _, file(TrilegalFile), sha256(TrilegalHash)),
            _, _),
    _{mist:_{file:MistFile, sha256:MistHash},
      trilegal:_{file:TrilegalFile, sha256:TrilegalHash}}).
