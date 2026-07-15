# Model scope and scientific boundaries

ExoProof 0.1 is a bounded validation engine. A rejection means “inconsistent
with this declared model and evidence set,” never “impossible in nature.”

## Implemented physics

- conservative interval arithmetic with one-ULP outward expansion;
- radius ratio from transit depth;
- Seager–Mallén-Ornelas impact parameter, transit-derived `a/R_star`, and
  stellar-density equations with explicit assumptions;
- companion radius from radius ratio and stellar radius;
- Keplerian semi-major axis in the negligible-companion-mass approximation;
- circular, central-transit duration upper bound with a declared 10% tolerance;
- ingress-to-total-duration ratio;
- blended-source flux and centroid-motion geometry;
- reusable sum, product, non-negative-square, and subset contractors;
- deterministic branch-and-prune search with proof events and local cores.

## Bounded hypotheses

`transiting_planet` checks size, transit-duration geometry, odd/even consistency,
and secondary-eclipse evidence. Its 30 Earth-radius ceiling is deliberately
generous and is not a mass-based planet definition.

`target_eclipsing_binary` currently rejects only the shallow, non-grazing corner
of binary parameter space. It uses a conservative minimum stellar radius plus
ingress shape. A rejection does not cover all grazing, diluted, eccentric, or
compact-object binaries.

The deterministic `background_eclipsing_binary` audit tests one supplied
contaminant. The population validator separately draws anonymous field stars
from the pinned target-direction TRILEGAL run; it does not yet query and address
actual nearby catalog sources individually.

`background_transiting_planet` is Morton's `Bpl` class. The current conservative
deterministic model shares brightness and centroid exclusions with the
background-binary model. The population validator supplies TRILEGAL host stars
and a declared planet-radius distribution, but remains unresolved until those
priors and the nearby-source inventory are calibrated.

`hierarchical_eclipsing_binary` has a first representative MIST-based population
but remains inside an unresolved model boundary without contrast curves and
calibrated multiplicity or multicolor likelihoods.

## Deliberate omissions

This release has Morton's probability algebra and an inspectable target-specific
MIST/TRILEGAL population generator. The generator is pinned and replayable but
not calibrated. Its weighted rare-event proposal is explicit and audited but
still exhibits background-scenario weight concentration and seed disagreement.
It also has no limb-darkened light-curve fit, eccentric orbit
contractor, radial-velocity likelihood, contrast-curve ingestion, nearby-star
catalog, or archive-scale benchmark. Those belong in later milestones.

The archive rows and scenario fixtures are labeled separately. In particular,
the synthetic centroid and odd/even measurements attached to named planets are
there to exercise proof behavior; they are not observational claims.
