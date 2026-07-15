# Explaining a target-specific FPP

Two commands expose why a small FPP appeared:

```sh
./bin/exoproof explain-fpp kepler_10_b
./bin/exoproof evidence-ablation kepler_10_b
```

Add `--term` to either command for the complete replayable Prolog term.

## Decomposition

`explain-fpp` prints each scenario's mean prior, likelihood density, evidence
contribution and effective sample size. The prior is Morton's product of
existence probability, eclipse geometry and appropriate-eclipse fraction. The
likelihood and evidence columns are densities in the declared
depth–duration–slope coordinates; they are not individually constrained to the
range zero to one. Their normalized ratio is what enters FPP.

For the current pinned Kepler-10 b fixture run, the decomposition shows that
the target and hierarchical EB populations have an appropriate-eclipse
fraction of zero, while the two background likelihoods are concentrated in
only a few effective draws.

## Leave-one-evidence-out replay

Every ablation reuses the baseline's final sample count and exact seed set. The
stellar systems, planet draws, orbits and sky separations therefore remain
identical; only the named evidence gate changes.

Evidence has one of four declared roles:

- `required`: removal returns `unresolved_model_collapse` because the current
  generator cannot construct the model without it;
- `filter`: removal bypasses one appropriate-eclipse follow-up constraint;
- `likelihood`: removal replaces that observed shape coordinate with an
  effectively flat Gaussian factor, a documented marginalization
  approximation;
- `unused`: the result is exactly unchanged and the command states which other
  ExoProof subsystem consumes the measurement, if any.

The pinned naïve run currently finds:

| Evidence removed | Replayed FPP | Change |
| --- | ---: | ---: |
| none | `4.6696e-15` | baseline |
| centroid limit | `3.2969e-5` | `+9.849` orders |
| transit duration | `5.6097e-9` | `+6.080` orders |
| ingress duration | `4.7639e-15` | `+0.009` orders |
| secondary-eclipse limit | `4.6696e-15` | approximately zero |

Thus the absurdly small number is primarily caused by the synthetic centroid
fixture, not by the ingress fixture. This does not rehabilitate the result: it
is direct evidence that the current FPP must remain
`unresolved_model_boundary`.

The weighted sampler changes the baseline FPP to `6.50e-7`; under identical
weighted replay, removing the centroid limit raises it to `5.35e-5` (`+1.915`
orders). The centroid fixture remains dominant, but the large naïve/weighted
disagreement is now itself a convergence failure rather than a result to hide.

## Convergence diagnosis

The explanation compares scenario ESS with a target of 200, reports the
independent-seed evidence range and distinguishes:

- all draws removed by a follow-up filter;
- likelihood-weight concentration;
- disagreement across independent seeds.

It extrapolates the current draw efficiency only as a diagnostic. For the
pinned run, background EB and background-planet populations would require
roughly 141,000 and 277,000 draws per seed, respectively, if sampling efficiency
did not improve. The recommended method is instead to condition on eclipse
geometry, stratify companion/depth regimes, importance-sample the observed
shape neighborhood and retain explicit importance weights.
