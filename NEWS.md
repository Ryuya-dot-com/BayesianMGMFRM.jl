# BayesianMGMFRM.jl release notes

## 0.2.0 (2026-12-04)

### Updating an existing analysis

- **Specify the model and prior.** For a standard one-dimensional Bayesian fit,
  pass `prior = :default` to `mfrm_spec`. It estimates population mean and
  spread and centers the rater and item effects. To fit by maximum likelihood,
  use `prior = :none` and select `method = :mmle` or `:jmle` in `fit`.
  [Reference-coded examples for earlier analyses](examples/legacy/README.md)
- **Check the category steps in scalar GMFRM.** With
  rater slopes, the default is rater-specific steps. With item slopes alone,
  it is item-specific steps. Set the step owner explicitly to reproduce an
  earlier analysis. For the scalar two-slope model, select the response
  multiplier explicitly when reproducing the printed equation (1.0) or its
  Stan appendix (1.7). [Model equations](docs/src/model-equations.md)
- **Update imports.** Import older types such as `FacetSpec`, `MFRMFit` and
  `MFRMPrior` from `BayesianMGMFRM.Legacy`. For code accepting multiple model
  types, use `AbstractMFRMSpec` and `AbstractMFRMFit`.
  The extensions namespace is now `BayesianMGMFRM.Models`. The previous
  name, `BayesianMGMFRM.Experimental`, remains an alias.

### New analyses

- Compare raters and tasks, estimate scores under a common rating plan (Fair
  Average), or examine agreement between criteria scored on the same performance.
  The [model guide](docs/src/scope.md) lists the designs each method supports.
- For independent two-trait designs with a pure Q matrix, both
  `GeneralizedPrior` and `NormalizedMGMFRMPrior` now have Domain-Scoped
  estimation. The correlated two-trait model with an explicit raw prior and
  `Correlated3D` with unit population SDs have their own design checks.
  [Model specifications](docs/src/experimental.md)
- When a judge gives similar scores across criteria, use their posterior class
  probability to choose ratings to inspect. Check the scores by criterion for
  middle-category use. This use is Experimental. A probability of 0.80 was a
  comparison point in simulations and does not establish a cutoff for flagging
  judges. [Criterion scoring](docs/src/criterion-collapse.md)
- For an item that uses two skills, compare predictions when the skills average
  together and when the weaker skill limits the score. This comparison remains
  Experimental. [Two-skill scoring](docs/src/experimental.md#choosing-an-ordinal-aggregation-rule-for-multi-skill-rubrics)
- For paired ratings, `JointRatings` supports within-criterion contrasts and
  `OrdinalAssociation` estimates the common adjacent log odds ratio. These
  operations have Domain-Scoped support when their design checks pass.
  [Star association](docs/src/star-association.md) remains Experimental and now
  reports overlap and Monte Carlo precision for each within-event association.
- Link panels using the mean of selected common items in one-dimensional Julia
  MMLE with fixed shared steps and population SD. For Bayesian calibration
  transfer or grouped plausible values, see the [group comparison guide](docs/src/equating-and-populations.md).
- Estimate how score reliability changes with the number of judges or tasks.
  Gaussian generalizability theory supports ML, REML and Bayesian estimation in Julia.
  [Generalizability studies](docs/src/multivariate-generalizability.md)
- The [R interface](interfaces/R/BayesianMGMFRM/README.md) fits models from a
  data frame and computes contrasts from saved results.

### Changes to reported results

- Person reliability from a standard Bayesian fit describes the fitted cohort.
  Its Monte Carlo standard error measures numerical precision. The former
  proxy interval and population reliability fields return `missing`. Regenerate
  these summaries from the original draws to update an older report.
- A single eligible pair of criteria has a raw residual correlation (Q3).
  The mean-adjusted statistic needs at least two eligible pairs.
- An assessment ID identifies one rater scoring one person's performance.
  Several raters can still score the same performance using separate assessment IDs.
- In linked group comparisons with an estimated reference intercept, the Julia
  contrast now uses the requested group coefficient. MMLE intervals between
  two groups include independent anchor covariance.

## 0.1.2 (unreleased)

Changes developed for this version are included in `0.2.0`.

## 0.1.1

Added approximate Infit and Outfit statistics, a scalar generalized-model example,
and export of fit reports with `fit_report_public`. Existing 0.1.0 report bundles
remain readable. [Full 0.1.1 release notes](https://github.com/Ryuya-dot-com/BayesianMGMFRM.jl/blob/v0.1.1/NEWS.md)

## 0.1.0

Initial registered release with long-format ratings, Bayesian rating-scale and
partial-credit models, diagnostics and posterior predictive checks.
