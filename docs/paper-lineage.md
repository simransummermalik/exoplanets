# Paper lineage

ExoProof separates two things that Morton (2012) combines in a validation run:

1. deterministic physical admissibility and contradiction proofs; and
2. population-dependent priors and likelihoods used to calculate FPP.

This prevents a low-probability scenario from being described as physically
impossible and prevents a hard contradiction from being hidden inside a score.

## Morton (2012)

Source: Timothy D. Morton, *An Efficient Automated Validation Procedure for
Exoplanet Transit Candidates*, ApJ 761:6.

| Paper element | ExoProof implementation |
| --- | --- |
| Equations 1–2, posterior and FPP | `posterior_fpp/4` |
| Section III.2, prior = existence × geometry × appropriate | `scenario_prior/5` |
| Equation 3, eccentric eclipse probability | `eclipse_probability/7` |
| Section III.3, depth/duration/slope distribution | `representative_population_score/7` |
| `FPP = 1 / (1 + f_p P)` | `specific_occurrence_fpp/3` |
| Validation occurrence threshold | `validation_specific_occurrence/3` |

The statistical kernel consumes explicit `instance/4` population terms for
unweighted callers and `instance/5` terms carrying `importance_weight/1` for
weighted populations. The
target validator now constructs those instances from a pinned MIST v1.2
isochrone, a target-direction TRILEGAL 1.7 field, and declared demographic
approximations. Its likelihood is a diagonal Gaussian KDE overlap with explicit
bandwidths and reported effective sample size. Morton used scipy's multivariate
`gaussian_kde` and integrated it against an MCMC trapezoid posterior. ExoProof's
version preserves the paper's three observables and Bayesian structure, but is
not a numerical reproduction of vespa.

The weighted extension applies the target/proposal density ratio to geometry,
appropriate-eclipse fractions and KDE overlap, while reporting raw-weight and
kernel-weight diagnostics separately. The naïve implementation remains an
independent baseline; see [importance-sampling.md](importance-sampling.md).

The paper also models a blended background transiting planet (`Bpl`). ExoProof
exposes this as `background_transiting_planet`. Its first conservative model can
use brightness and centroid contradictions, but it remains unresolved without
contaminant stellar properties and a planet-radius population.

## Seager & Mallén-Ornelas (2003)

Source: Sara Seager and Gabriela Mallén-Ornelas, *On the Unique Solution of
Planet and Star Parameters from an Extrasolar Planet Transit Light Curve*, ApJ
585:1038–1055.

| Equation | Quantity | ExoProof predicate |
| --- | --- | --- |
| 6 | planet/star radius ratio | `radius_ratio/4` |
| 7 | impact parameter | `impact_parameter/4` |
| 8 | transit-derived `a/R_star` | `transit_scaled_semi_major_axis/4` |
| 9 | transit-derived stellar density | `transit_stellar_density/4` |

The proof term records the paper's assumptions: circular orbit, dark companion,
negligible planet mass, single unblended star, and measurable contact times.
Here `ingress_duration` means one first-to-second-contact ingress, so
`t_F = t_T - 2 t_ingress`.

Run:

```sh
./bin/exoproof paper kepler_10_b
./bin/exoproof validate kepler_10_b
./bin/exoproof fpp 1000 0.2
./bin/exoproof validation-rate 1000 0.005
```

An FPP calculated from an arbitrary `P` is a sensitivity calculation, not a
validation. The target command pins representative populations, but its
demographics and likelihood are not calibrated and its current follow-up
evidence is synthetic. It therefore emits `unresolved_model_boundary`.
