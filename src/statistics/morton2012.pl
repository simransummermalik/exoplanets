:- module(morton2012, [
    eclipse_probability/7,
    scenario_prior/5,
    representative_population_score/7,
    posterior_fpp/4,
    morton_fpp/5,
    specific_occurrence_fpp/3,
    validation_specific_occurrence/3
]).

/** <module> Inspectable statistical kernel following Morton (2012)

This module implements the algebraic framework of Morton (2012) while leaving
the astrophysical population generation outside the kernel. Population members
are explicit terms and can therefore be pinned, inspected, and independently
generated. The 3-D likelihood uses diagonal Gaussian kernels with an explicit
bandwidth; this is a documented approximation to Morton's scipy gaussian_kde
and MCMC-posterior overlap, not a bit-for-bit vespa reproduction.
*/

eclipse_probability(Radius1, Radius2, SemiMajorAxis, Eccentricity,
                    OmegaRadians, EclipseKind, Probability) :-
    maplist(must_be_positive, [Radius1, Radius2, SemiMajorAxis]),
    must_be(number, Eccentricity),
    Eccentricity >= 0.0,
    Eccentricity < 1.0,
    must_be(number, OmegaRadians),
    eclipse_sign(EclipseKind, Sign),
    OrientationFactor is
        (1.0 + Sign * Eccentricity * sin(OmegaRadians)) /
        (1.0 - Eccentricity * Eccentricity),
    Raw is ((Radius1 + Radius2) / SemiMajorAxis) * OrientationFactor,
    Probability is max(0.0, min(1.0, Raw)).

scenario_prior(ExistenceProbability, EclipseProbability,
               AppropriateProbability, Prior,
               proof(citation(morton_2012, section('III.2')),
                     product([existence(ExistenceProbability),
                              eclipse_geometry(EclipseProbability),
                              appropriate_eclipse(AppropriateProbability)]))) :-
    maplist(must_be_probability,
            [ExistenceProbability, EclipseProbability, AppropriateProbability]),
    Prior is ExistenceProbability * EclipseProbability * AppropriateProbability.

representative_population_score(Scenario, ExistenceProbability, Instances,
                                ObservedShape, Bandwidth,
                                score(Scenario, prior(Prior), likelihood(Likelihood),
                                      contribution(Contribution)),
                                proof(population_size(Count),
                                      geometry_mean(GeometryProbability),
                                      appropriate_fraction(AppropriateProbability),
                                      prior(PriorProof),
                                      likelihood(LikelihoodProof))) :-
    must_be(atom, Scenario),
    must_be_probability(ExistenceProbability),
    must_be(list, Instances),
    Instances \= [],
    length(Instances, Count),
    population_geometry(Instances, GeometryProbability),
    population_appropriate_fraction(Instances, AppropriateProbability),
    scenario_prior(ExistenceProbability, GeometryProbability,
                   AppropriateProbability, Prior, PriorProof),
    shape_likelihood(Instances, ObservedShape, Bandwidth,
                     Likelihood, LikelihoodProof),
    Contribution is Prior * Likelihood.

posterior_fpp(Scores, PlanetPosterior, FPP,
              proof(citation(morton_2012, equations(1, 2)),
                    planet_contribution(PlanetContribution),
                    false_positive_contribution(FalseContribution),
                    normalization(Total))) :-
    score_contribution(Scores, transiting_planet, PlanetContribution),
    false_contribution(Scores, FalseContribution),
    Total is PlanetContribution + FalseContribution,
    Total > 0.0,
    PlanetPosterior is PlanetContribution / Total,
    FPP is 1.0 - PlanetPosterior.

morton_fpp(Scores, SpecificOccurrenceRate, FPP, PlanetEvidenceFactor,
           proof(citation(morton_2012, equations(fppagain, 'FPPsimplified')),
                 specific_occurrence_rate(SpecificOccurrenceRate),
                 planet_term(PlanetTerm), false_positive_term(FalseTerm),
                 planet_evidence_factor(PlanetEvidenceFactor))) :-
    must_be_probability(SpecificOccurrenceRate),
    score_contribution(Scores, transiting_planet, PlanetTerm),
    false_contribution(Scores, FalseTerm),
    FalseTerm > 0.0,
    PlanetEvidenceFactor is PlanetTerm / FalseTerm,
    specific_occurrence_fpp(PlanetEvidenceFactor, SpecificOccurrenceRate, FPP).

specific_occurrence_fpp(PlanetEvidenceFactor, SpecificOccurrenceRate, FPP) :-
    must_be_positive(PlanetEvidenceFactor),
    must_be_probability(SpecificOccurrenceRate),
    FPP is 1.0 / (1.0 + SpecificOccurrenceRate * PlanetEvidenceFactor).

validation_specific_occurrence(PlanetEvidenceFactor, ValidationFPP,
                               RequiredSpecificOccurrence) :-
    must_be_positive(PlanetEvidenceFactor),
    must_be_probability(ValidationFPP),
    ValidationFPP > 0.0,
    RequiredSpecificOccurrence is
        (1.0 - ValidationFPP) / (PlanetEvidenceFactor * ValidationFPP).

population_geometry(Instances, Mean) :-
    findall(Weight-Probability,
            ( member(Instance, Instances),
              instance_geometry(Instance, Probability),
              instance_weight(Instance, Weight)
            ),
            WeightedProbabilities),
    weighted_mean(WeightedProbabilities, Mean).

instance_geometry(instance(_, orbit(R1, R2, A, E, Omega, Kind), _, _), Probability) :-
    eclipse_probability(R1, R2, A, E, Omega, Kind, Probability).
instance_geometry(instance(_, orbit(R1, R2, A, E, Omega, Kind), _, _, _), Probability) :-
    eclipse_probability(R1, R2, A, E, Omega, Kind, Probability).

population_appropriate_fraction(Instances, Fraction) :-
    findall(Weight, (member(Instance, Instances), instance_weight(Instance, Weight)),
            AllWeights),
    findall(Weight,
            ( member(Instance, Instances), is_appropriate(Instance),
              instance_weight(Instance, Weight) ),
            AppropriateWeights),
    sum_list(AllWeights, TotalWeight),
    sum_list(AppropriateWeights, AppropriateWeight),
    Fraction is AppropriateWeight / TotalWeight.

is_appropriate(instance(_, _, appropriate(true), _)).
is_appropriate(instance(_, _, appropriate(true), _, _)).

shape_likelihood(Instances,
                 observed_shape(shape(ObservedDepth, ObservedDuration, ObservedSlope),
                                sigma(DepthSigma, DurationSigma, SlopeSigma)),
                 bandwidth(DepthBandwidth, DurationBandwidth, SlopeBandwidth),
                 Likelihood,
                 proof(citation(morton_2012, section('III.3')),
                       approximation(diagonal_gaussian_kde_overlap,
                           importance_diagnostics(
                               raw_weight_effective_sample_size(RawWeightESS),
                               maximum_normalized_weight(MaxNormalizedWeight),
                               weight_coefficient_of_variation(WeightCV))),
                       accepted_shape_count(Count),
                       effective_sample_size(EffectiveSampleSize),
                       bandwidth(DepthBandwidth, DurationBandwidth,
                                 SlopeBandwidth))) :-
    maplist(must_be_positive,
            [DepthSigma, DurationSigma, SlopeSigma,
             DepthBandwidth, DurationBandwidth, SlopeBandwidth]),
    findall(Weight-Kernel,
            ( member(Instance, Instances),
              instance_shape(Instance, true, Depth, Duration, Slope),
              instance_weight(Instance, Weight),
              gaussian_overlap(Depth, ObservedDepth, DepthBandwidth, DepthSigma, KD),
              gaussian_overlap(Duration, ObservedDuration,
                               DurationBandwidth, DurationSigma, KT),
              gaussian_overlap(Slope, ObservedSlope,
                               SlopeBandwidth, SlopeSigma, KS),
              Kernel is KD * KT * KS
            ),
            WeightedKernels),
    length(WeightedKernels, Count),
    importance_diagnostics(Instances, RawWeightESS, MaxNormalizedWeight, WeightCV),
    (   Count =:= 0
    ->  Likelihood = 0.0,
        EffectiveSampleSize = 0.0
    ;   findall(Weight, member(Weight-_, WeightedKernels), AcceptedWeights),
        findall(WeightedKernel,
                ( member(Weight-Kernel, WeightedKernels),
                  WeightedKernel is Weight * Kernel ),
                WeightedKernelValues),
        sum_list(AcceptedWeights, AcceptedWeight),
        sum_list(WeightedKernelValues, Sum),
        Likelihood is Sum / AcceptedWeight,
        sum_squares(WeightedKernelValues, SumSquares),
        (   SumSquares =:= 0.0
        ->  EffectiveSampleSize = 0.0
        ;   EffectiveSampleSize is (Sum * Sum) / SumSquares
        )
    ).

instance_shape(instance(_, _, appropriate(Bool), shape(D, T, S)), Bool, D, T, S).
instance_shape(instance(_, _, appropriate(Bool), shape(D, T, S), _), Bool, D, T, S).

instance_weight(instance(_, _, _, _), 1.0).
instance_weight(instance(_, _, _, _, importance_weight(Weight)), Weight) :-
    must_be_positive(Weight).

weighted_mean(Pairs, Mean) :-
    findall(Weight, member(Weight-_, Pairs), Weights),
    findall(Product,
            ( member(Weight-Value, Pairs), Product is Weight * Value ),
            Products),
    sum_list(Weights, TotalWeight),
    sum_list(Products, Total),
    Mean is Total / TotalWeight.

importance_diagnostics(Instances, ESS, MaxNormalized, CV) :-
    findall(Weight,
            ( member(Instance, Instances), instance_weight(Instance, Weight) ),
            Weights),
    sum_list(Weights, Sum),
    sum_squares(Weights, SumSquares),
    length(Weights, Count),
    ESS is (Sum * Sum) / SumSquares,
    max_list(Weights, Maximum),
    MaxNormalized is Maximum / Sum,
    CVSquared is max(0.0, Count * SumSquares / (Sum * Sum) - 1.0),
    CV is sqrt(CVSquared).

sum_squares([], 0.0).
sum_squares([Value|Values], Sum) :-
    sum_squares(Values, Rest),
    Sum is Rest + Value * Value.

gaussian_overlap(ModelValue, ObservedValue, ModelBandwidth,
                 ObservedSigma, Density) :-
    maplist(must_be(number), [ModelValue, ObservedValue]),
    Variance is ModelBandwidth * ModelBandwidth + ObservedSigma * ObservedSigma,
    Delta is ObservedValue - ModelValue,
    Normalization is 1.0 / sqrt(2.0 * pi * Variance),
    Density is Normalization * exp(-(Delta * Delta) / (2.0 * Variance)).

score_contribution(Scores, Scenario, Contribution) :-
    member(score(Scenario, _, _, contribution(Contribution)), Scores),
    !.

false_contribution(Scores, Total) :-
    findall(Contribution,
            ( member(score(Scenario, _, _, contribution(Contribution)), Scores),
              Scenario \= transiting_planet
            ),
            Contributions),
    sum_list(Contributions, Total).

eclipse_sign(primary, 1.0).
eclipse_sign(secondary, -1.0).

must_be_probability(Value) :-
    must_be(number, Value),
    (   Value >= 0.0, Value =< 1.0
    ->  true
    ;   throw(error(domain_error(probability, Value), _))
    ).

must_be_positive(Value) :-
    must_be(number, Value),
    (   Value > 0.0
    ->  true
    ;   throw(error(domain_error(positive_number, Value), _))
    ).
