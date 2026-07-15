# Target-specific population validation

`./bin/exoproof validate kepler_10_b` builds representative populations for
Morton's five scenario classes and evaluates them against the observed
depth–duration–slope vector. It is a runnable extension of the Morton (2012)
paper lineage, not a calibrated reproduction of vespa.

## Pinned astrophysical inputs

The Kepler-10 b run uses a MIST v1.2 isochrone at the archive age and
metallicity and a TRILEGAL 1.7 field generated at the target coordinates. The
files, service settings, row counts and SHA-256 hashes are recorded in
`corpus/manifests/kepler-10-population.json`. Hashes are recomputed at runtime
and copied into `population-summary.json`.

The scenario generator emits inspectable terms containing the foreground star,
contaminating star, companion, orbit, intrinsic eclipse, dilution, predicted
shape, follow-up appropriateness, prior weight, deterministic seed, draw index,
demographic approximation and source identifiers. The Morton adapter preserves
the draw identity as `draw(Scenario, Seed, Index)`.

## Five generated populations

- `transiting_planet`: planets around the target, conditioned on eclipsing
  geometry, with a local radius draw around the measured depth;
- `target_eclipsing_binary`: a target companion selected from the coeval MIST
  isochrone;
- `hierarchical_eclipsing_binary`: an unresolved, diluted bound binary with two
  MIST companions;
- `background_eclipsing_binary`: a TRILEGAL field primary plus a MIST-mapped
  stellar companion and area-uniform sky separation;
- `background_transiting_planet`: a TRILEGAL host plus an `R^-2` planet-radius
  draw and area-uniform sky separation.

Short-period binaries are circularized in this first declared approximation.
The binary fraction and broad mass-ratio model are Raghavan et al. (2010)
inspired, but they are not claimed to be a calibrated period-conditioned
population. That limitation is machine-readable in the certificate.

## Adaptive convergence

The default run evaluates 250, 500, 1,000 and 2,000 instances per scenario per
seed, stopping only when all gates pass:

1. independent-seed FPP deviation is at most `1e-4`;
2. aggregate and minimum per-scenario kernel ESS exceed the threshold;
3. scenario evidence agrees across seeds within the declared relative limit;
4. raw importance-weight ESS exceeds the declared fraction of samples;
5. no normalized importance weight exceeds the declared maximum share.

Each scenario reports its own KDE effective sample size and appropriate-eclipse
fraction. Zero accepted systems remain zero and are not replaced by an
arbitrary likelihood floor. A run that reaches the maximum sample count without
passing the gates reports `converged(false)`.

## Interpretation boundary

The current Kepler-10 b result is always `unresolved_model_boundary`, regardless
of its numerical FPP, because its ingress, centroid and secondary-eclipse
evidence are synthetic fixtures and there is no raw light-curve posterior or
nearby-source catalog. This is deliberate: a small number is not allowed to
silently become a validation claim.

The command writes:

- `artifacts/kepler_10_b/validation-certificate.json`
- `artifacts/kepler_10_b/population-summary.json`

Unsupported targets return `unresolved_unsupported_target` rather than falling
back to generic populations.

The companion [FPP explanation](fpp-explanation.md) documents deterministic
leave-one-evidence-out replay and scenario-specific convergence failure causes.
The [importance-sampling note](importance-sampling.md) defines the weighted
proposal, estimator and independent naïve comparison.
