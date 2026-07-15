# Weighted rare-event sampling

ExoProof keeps two independent population generators:

```sh
./bin/exoproof validate kepler_10_b --sampler naive
./bin/exoproof validate kepler_10_b --sampler stratified
./bin/exoproof sampling-compare kepler_10_b
```

The naïve sampler remains the control. The stratified sampler does not replace
or silently tune its output.

## Proposal construction

The target distributions remain the declared binary and planet demographics.
The weighted proposal increases draws in rare regions using:

- a target/focused mixture for binary mass ratio, concentrating one component
  at low mass ratio;
- a target/focused mixture for impact parameter, centering one component on
  the impact parameter implied by the observed transit duration;
- a target planet-radius component mixed with a window around the radius needed
  to reproduce the observed diluted background-planet depth;
- exact area-coordinate strata for close, intermediate and wide background
  separations;
- quantile strata for the local target-planet radius draw.

Joint strata cycle over different mixed-radix digits, so multidimensional draws
cover the joint cells rather than following a correlated diagonal.

Every population term contains `prior_weight(Weight)` and records
`generator(exoproof_population_v2, sampler(Sampler), weight(Weight))`. The
Morton adapter carries this into `importance_weight(Weight)`.

## Weighted estimators

For target density `p(x)` and proposal density `q(x)`, each draw carries
`w = p(x)/q(x)`. ExoProof uses self-normalized estimates for geometry and the
appropriate-eclipse fraction. The likelihood among appropriate systems is:

```text
sum(w_i K_i) / sum(w_i)
```

where `K_i` is the depth–duration–slope kernel. Kernel ESS is computed from
`w_i K_i`; raw-weight ESS, maximum normalized weight and weight coefficient of
variation are reported separately.

The convergence certificate now requires all of:

- FPP agreement across seeds;
- scenario evidence agreement across seeds;
- aggregate and minimum per-scenario kernel ESS;
- raw-weight ESS above the declared fraction of raw draws;
- maximum normalized importance weight below its declared limit.

## Current Kepler-10 b result

At 2,000 draws per scenario per seed:

| Quantity | Naïve | Stratified importance |
| --- | ---: | ---: |
| FPP | `4.67e-15` | `6.50e-7` |
| Planet kernel ESS | `160.7` | `302.2` |
| Background EB kernel ESS | `2.83` | `1.14` |
| Background planet kernel ESS | `1.45` | `4.10` |

The eight-order FPP disagreement demonstrates that the naïve rare-event result
was not trustworthy. It does not establish that the weighted value is correct:
background kernel ESS, raw-weight ESS and independent-seed agreement still
fail. Both runs remain `unresolved_model_boundary`.

Under weighted replay, disabling the synthetic centroid fixture raises FPP to
`5.35e-5`, still the dominant evidence ablation. The next sampling work should
target the remaining background shape-weight concentration and validate the
proposal against known integrals before increasing raw draw counts.

