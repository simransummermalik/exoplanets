# ExoProof Currently In Progress

ExoProof audits exoplanet candidates against 5 astrophysical hypotheses. It
uses interval arithmetic, generated stellar populations and checkable Prolog
terms.

The project has 2 separate parts:

- a deterministic audit that finds support, open questions and contradictions
- a statistical audit that calculates a target-specific false-positive
  probability (FPP) and checks whether the calculation converged

ExoProof does not currently validate Kepler-10 b. Its follow-up evidence
includes synthetic fixtures. Its false-positive populations also fail sampling
checks. The result remains `unresolved_model_boundary`.

Read [model scope and scientific boundaries](docs/model-scope.md) before using
an output in research.

## Install and test

You need SWI-Prolog 10.x. The project has no third-party Prolog package
dependencies.

```sh
swipl --version
make test
```

The MIST and TRILEGAL inputs are already pinned in `corpus/`. Normal runs do not
need network access.

## Run an audit

```sh
./bin/exoproof audit kepler_10_b
```

The audit derives transit and companion properties. It then checks each
hypothesis against the supplied evidence.

Use `--term` to print the full Prolog result:

```sh
./bin/exoproof audit kepler_10_b --term
```

The audit checks these hypotheses:

| Hypothesis | Model |
| --- | --- |
| `transiting_planet` | a planet transits the target star |
| `target_eclipsing_binary` | a stellar companion eclipses the target star |
| `hierarchical_eclipsing_binary` | a bound unresolved binary produces a diluted eclipse |
| `background_eclipsing_binary` | a field binary produces a diluted eclipse |
| `background_transiting_planet` | a planet transits a field star |

Each certificate has this form:

```prolog
certificate(
    Hypothesis,
    Status,
    proof(SupportingDeductionIds),
    CoreOrNone,
    open(Requirements),
    findings(AllFindings)
).
```

The status is one of:

- `admissible` when the model has a surviving parameter region
- `rejected` when a declared constraint produces a contradiction
- `unresolved` when the model or evidence is incomplete

A rejection only applies to the declared model. It does not mean the scenario
is impossible in nature.

See [certificate terms](docs/certificates.md) for the full schema.

## Run population validation

The default command uses the naïve sampler:

```sh
./bin/exoproof validate kepler_10_b
```

Run the weighted sampler separately:

```sh
./bin/exoproof validate kepler_10_b --sampler stratified
```

Both commands:

- generate populations for all 5 hypotheses
- use 4 deterministic seeds
- try 250, 500, 1,000 and 2,000 draws per scenario
- calculate scenario priors, likelihoods and evidence
- report effective sample size and seed agreement
- write a JSON certificate and population summary

Unsupported targets return `unresolved_unsupported_target`. ExoProof does not
reuse the Kepler-10 b population inputs for another target.

## Current Kepler-10 b result

The 2 samplers disagree by about 8 orders of magnitude:

| Measure | Naïve | Weighted |
| --- | ---: | ---: |
| mean FPP | `4.6696e-15` | `6.5044e-7` |
| planet kernel ESS | `160.7` | `302.2` |
| background EB kernel ESS | `2.83` | `1.14` |
| background planet kernel ESS | `1.45` | `4.10` |
| minimum raw-weight ESS | `2000.0` | `208.1` |
| maximum normalized weight | `5.0e-4` | `5.90e-3` |
| converged | no | no |
| status | `unresolved_model_boundary` | `unresolved_model_boundary` |

The weighted result is not a replacement answer. The disagreement shows that
the naïve run missed rare false-positive systems. The weighted run still has
too few useful background draws.

Compare both runs directly:

```sh
./bin/exoproof sampling-compare kepler_10_b
```

This prints FPP, scenario evidence, kernel ESS, raw-weight ESS and maximum
weight share for each sampler.

## Explain the FPP

```sh
./bin/exoproof explain-fpp kepler_10_b
./bin/exoproof explain-fpp kepler_10_b --sampler stratified
```

The command splits each scenario into:

- prior
- likelihood density
- evidence contribution
- accepted population fraction
- effective sample size

It then removes one evidence item at a time. Each replay uses the same seeds and
the same generated systems.

The weighted replay gives these results:

| Evidence removed | FPP | Change |
| --- | ---: | ---: |
| none | `6.5044e-7` | baseline |
| centroid limit | `5.3467e-5` | `+1.915` orders |
| transit duration | `1.3892e-6` | `+0.330` orders |
| ingress duration | `9.8795e-7` | `+0.182` orders |
| secondary-eclipse limit | `6.8692e-7` | `+0.024` orders |

The synthetic centroid limit is still the strongest constraint. The default
run keeps it. The ablation only disables it for the controlled replay.

Run the ablation table on its own:

```sh
./bin/exoproof evidence-ablation kepler_10_b
```

Evidence has one of these roles:

- `required` means removal makes the model collapse
- `filter` means the replay skips a follow-up constraint
- `likelihood` means the replay flattens that shape coordinate
- `unused` means the population validator does not use the value

Use `--term` with `explain-fpp`, `evidence-ablation` or `sampling-compare` to
print the full Prolog term.

See [explaining a target-specific FPP](docs/fpp-explanation.md) for the method.

## How the population calculation works

The Kepler-10 b population run uses:

- a MIST v1.2 isochrone at the target age and metallicity
- a TRILEGAL 1.7 field at the target coordinates
- a declared binary model based on Raghavan et al. (2010)
- an `R^-2` planet-radius distribution from 0.5 to 20 Earth radii
- circular short-period orbits
- a 2 arcsecond confusion radius

For each scenario, ExoProof calculates:

```text
prior = existence × eclipse geometry × appropriate-eclipse fraction
evidence = prior × shape likelihood density
FPP = 1 / (1 + occurrence rate × planet evidence factor)
```

The likelihood uses transit depth, total duration and duration divided by
ingress duration. It uses a diagonal Gaussian kernel density estimate.

Likelihood and evidence values are densities. They can be greater than 1. FPP
uses their normalized ratios.

See [target-specific population validation](docs/population-validation.md) for
the equations and assumptions.

## How weighted sampling works

The naïve sampler draws from the declared population and gives every draw
weight 1.

The weighted sampler draws more systems from rare regions. It focuses on:

- low binary mass ratios
- impact parameters near the observed duration
- background-planet radii near the required diluted depth
- close background sources
- target-planet radius quantiles

Each draw keeps the target-to-proposal density ratio `p(x)/q(x)`. The Morton
prior and likelihood calculations use this weight.

The weighted certificate reports:

- kernel ESS based on weighted likelihood values
- raw-weight ESS
- maximum normalized weight
- weight coefficient of variation

The weighted proposal is not calibrated. It improves some estimates and makes
other sampling failures easier to see.

See [weighted rare-event sampling](docs/importance-sampling.md) for the proposal
and estimator definitions.

## Convergence rules

The adaptive run can stop early only when all checks pass:

- every seed returns a numeric FPP
- maximum absolute FPP deviation is at most `1e-4`
- aggregate and per-scenario kernel ESS are at least 20
- scenario evidence spread is at most 0.75
- raw-weight ESS is at least 20% of raw draws
- no normalized weight exceeds 5% of total weight

The current runs reach 2,000 draws without passing these checks. A small FPP
does not override a failed convergence check.

## Evidence and target support

The named targets mix archive measurements with clearly labelled test fixtures:

| Target | Archive data | Fixtures | Population validation |
| --- | --- | --- | --- |
| `kepler_10_b` | period, depth, duration, stellar mass, stellar radius, reference radius | ingress, odd-even, centroid, secondary eclipse, nearby-source fields | supported but unresolved |
| `wasp_12_b` | period, depth, duration, stellar mass, stellar radius, reference radius | ingress, odd-even, secondary eclipse | unsupported |
| `synthetic_eb_1` | none | full synthetic case | unsupported |
| `ambiguous_1` | none | full synthetic case | unsupported |

The archive data came from the
[NASA Exoplanet Archive TAP service](https://exoplanetarchive.ipac.caltech.edu/docs/TAP/usingTAP.html)
on 14 July 2026.

The source queries, classifications and hashes are in:

- [demo corpus manifest](corpus/manifests/demo-corpus.json)
- [Kepler-10 population manifest](corpus/manifests/kepler-10-population.json)

The validator checks the MIST and TRILEGAL file hashes at runtime. The
certificate copies those hashes into its input record.

## Output files

The naïve and weighted runs write separate files:

| Run | Certificate | Population summary |
| --- | --- | --- |
| naïve | `artifacts/kepler_10_b/validation-certificate.json` | `artifacts/kepler_10_b/population-summary.json` |
| weighted | `artifacts/kepler_10_b/validation-certificate-stratified_importance.json` | `artifacts/kepler_10_b/population-summary-stratified_importance.json` |

The files record:

- sampler and generator version
- seeds and sample count
- scenario evidence intervals
- input hashes
- evidence policy
- kernel and weight diagnostics
- convergence result
- model boundaries

## Commands

| Command | Purpose |
| --- | --- |
| `exoproof list` | list targets |
| `exoproof audit TARGET` | run the deterministic audit |
| `exoproof audit TARGET --term` | print the full audit term |
| `exoproof audit TARGET --fault FAULT` | audit with an injected fault |
| `exoproof paper TARGET` | run the implemented transit equations |
| `exoproof validate TARGET` | run the naïve population sampler |
| `exoproof validate TARGET --sampler stratified` | run the weighted sampler |
| `exoproof explain-fpp TARGET` | split and ablate the FPP |
| `exoproof evidence-ablation TARGET` | run leave-one-evidence-out replay |
| `exoproof sampling-compare TARGET` | compare both samplers |
| `exoproof fpp FACTOR RATE` | evaluate the FPP equation directly |
| `exoproof validation-rate FACTOR FPP` | solve for the required occurrence rate |
| `exoproof explain TARGET HYPOTHESIS` | show a rejection core |
| `exoproof repair TARGET HYPOTHESIS` | show a modeled evidence change that reopens a hypothesis |
| `exoproof faults` | list fault injections |
| `exoproof fault TARGET FAULT` | compare baseline and faulted traces |

Use `./bin/exoproof` in place of `exoproof` when running from the repository.

## Tests and faults

Run all tests:

```sh
make test
```

Run tests and command-line smoke checks:

```sh
make check
```

The suite covers:

- interval arithmetic and unit conversion
- constraint propagation and rejection cores
- transit equations
- evidence provenance and fault injection
- MIST and TRILEGAL hashes
- deterministic population replay
- FPP ablation
- importance weights and normalization
- sampler comparison

List the available faults:

```sh
./bin/exoproof faults
```

For example:

```sh
./bin/exoproof fault kepler_10_b depth_percent_as_fraction
```

The report shows the first deduction that differs from the baseline.

## Project layout

```text
bin/                    command-line wrapper
corpus/                 observations, population files and manifests
artifacts/              generated certificates and summaries
src/cli/                command dispatch and output formatting
src/evidence/           evidence, provenance and certificates
src/hypotheses/         deterministic scenario models
src/physics/            transit and blended-source equations
src/population/         random generator, MIST, TRILEGAL and populations
src/quantities/         intervals and units
src/solver/             contractors, search and rejection cores
src/statistics/         Morton priors, likelihoods, weights and FPP
src/validation/         validation, ablation and sampler comparison
fault-campaigns/        repeatable fault runs
tests/                  unit and end-to-end tests
docs/                   method and scope documents
```

## Why Prolog

Prolog keeps the reasoning result as data. ExoProof uses this to:

- represent competing scenarios as separate rules
- propagate interval constraints in both directions
- return the failed rule and evidence when a model is rejected
- replay the same population under a different evidence policy
- keep physical rejection separate from statistical weighting

`src/solver/branch_and_prune.pl` records contractions, branches and local
contradictions during interval search.

## Add another target

To add a deterministic audit target:

1. Add the target, observations and source records to a corpus module.
2. Label each value as observational, derived or synthetic.
3. Use a supported quantity and canonical unit.
4. Add certificate tests for the expected status.

To add population validation:

1. Add coordinates, age, metallicity, distance and apparent magnitude to
   `corpus/population.pl`.
2. Declare the confusion radius and occurrence-rate assumption.
3. Pin a MIST isochrone and TRILEGAL field for the target.
4. Record the source settings and SHA-256 hashes in a manifest.
5. Add deterministic multi-seed tests.

If these inputs are missing, ExoProof returns
`unresolved_unsupported_target`.

## Limits

- the Kepler-10 b follow-up values are synthetic fixtures
- the background populations have low kernel ESS
- the weighted background populations still show weight degeneracy
- the binary and planet distributions are not calibrated
- the KDE ignores covariance between shape coordinates
- the orbit population assumes circular short-period systems
- the field model uses one 0.1 square degree TRILEGAL run
- field companions use the target MIST isochrone
- no real light-curve fit is included
- no contrast curves, radial velocities or nearby-source catalogue are included
- no blinded vespa or TRICERATOPS benchmark has been run

See [model scope and scientific boundaries](docs/model-scope.md) for details.

## Next work

Work is planned in this order:

1. Improve the weighted sampler while keeping the naïve run as a control.
2. Replace the synthetic centroid limit and repeat the convergence checks.
3. Ingest a real transit-duration measurement from the light curve.
4. Add nearby-source and contrast-curve evidence.
5. Compare scenario results with independent tools.

See the [research roadmap](docs/roadmap.md) for later work.

## Scientific sources

- [Morton 2012 validation method](https://arxiv.org/abs/1206.1568)
- [Seager and Mallén-Ornelas 2003 transit equations](https://arxiv.org/abs/astro-ph/0206228)
- [MIST solar-scaled models](https://arxiv.org/abs/1604.08592)
- [TRILEGAL Galactic star counts](https://arxiv.org/abs/astro-ph/0504047)
- [TRICERATOPS validation context](https://arxiv.org/abs/2002.00691)

ExoProof does not claim numerical equivalence to vespa or TRICERATOPS. See
[paper lineage](docs/paper-lineage.md) for the implementation map.

## More documentation

- [model scope and scientific boundaries](docs/model-scope.md)
- [certificate terms](docs/certificates.md)
- [paper lineage](docs/paper-lineage.md)
- [target-specific population validation](docs/population-validation.md)
- [explaining a target-specific FPP](docs/fpp-explanation.md)
- [weighted rare-event sampling](docs/importance-sampling.md)
- [research roadmap](docs/roadmap.md)

## License

See [LICENSE](LICENSE).
