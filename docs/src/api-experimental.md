# [Model Extensions API](@id Experimental-Model-API)

!!! note "Development manual"
    Use the [matching source and installation instructions](installation.md).
    This manual covers the development version. Each model guide gives its design requirements and interpretation limits.

These entries describe the callable model types and functions.
Their availability does not establish scientific support beyond the documented
model and prior configurations. Read the [model guide](experimental.md)
for equations, identifying constraints, prior scales, fitting examples and limitations.
For saved prediction comparison and named recovery, use the separate
[prediction and recovery candidate reference](api-prediction-recovery.md).

Each route reports its own support tier. For the default fixed-Q MGMFRM, call
`BayesianMGMFRM.ScaleIdentifiedMGMFRM.support_tier(target)` and inspect
`validate_design(target).domain_scoped_regime` before fitting. The former
module name `BayesianMGMFRM.Experimental` is an alias of `BayesianMGMFRM.Models`.

```@docs
BayesianMGMFRM.Models
BayesianMGMFRM.Experimental
BayesianMGMFRM.ScaleIdentifiedMGMFRM.support_tier
BayesianMGMFRM.Models.GMFRMFit
BayesianMGMFRM.Models.MGMFRMFit
BayesianMGMFRM.Models.MultidimensionalMFRMFit
BayesianMGMFRM.Models.CorrelatedMFRMSpec
BayesianMGMFRM.Models.CorrelatedMFRMFit
BayesianMGMFRM.Models.CorrelatedMGMFRMSpec
BayesianMGMFRM.Models.CorrelatedMGMFRMFit
BayesianMGMFRM.Models.ExchangeablePrior
BayesianMGMFRM.Models.ExchangeableMFRMFit
BayesianMGMFRM.Models.correlated
BayesianMGMFRM.Models.joint_rating_spec
BayesianMGMFRM.Models.slope_restriction
BayesianMGMFRM.Models.GeneralizedPrior
BayesianMGMFRM.Models.NormalizedMGMFRMPrior
BayesianMGMFRM.Models.MeanProfilePrior
BayesianMGMFRM.Models.NormalizedMGMFRMFit
BayesianMGMFRM.Models.ScaleIdentifiedMGMFRM
BayesianMGMFRM.Models.ScaleIdentifiedMGMFRMPrior
BayesianMGMFRM.Models.ScaleIdentifiedMGMFRMTarget
BayesianMGMFRM.Models.ScaleIdentifiedMGMFRMFit
BayesianMGMFRM.Models.scale_identified_target
BayesianMGMFRM.Models.surface_contract
BayesianMGMFRM.Models.free_latent_correlation_2d_contract
BayesianMGMFRM.Models.preview
BayesianMGMFRM.Models.prior_predict
BayesianMGMFRM.Models.prior_predictive_check
BayesianMGMFRM.Models.free_latent_correlation_2d_candidate
BayesianMGMFRM.Models.free_latent_correlation_2d_state
BayesianMGMFRM.Models.free_latent_correlation_2d_diagnostics
BayesianMGMFRM.Models.fit
BayesianMGMFRM.Models.fit_cache_key
BayesianMGMFRM.Models.cached_fit
```

## Multiplicative scale-identified MGMFRM

Use [`BayesianMGMFRM.Models.scale_identified_target`](@ref) or pass
[`BayesianMGMFRM.Models.ScaleIdentifiedMGMFRMPrior`](@ref) to
`Models.fit` to separate dimension ability SDs (`ability_sd[dim=d]`) from
within-dimension item loadings (`scale_identification = :geometric_mean_one` or
`:anchor_item`), then inspect `standardized_loading` on `scale = :model`:

```julia
target = BayesianMGMFRM.Models.scale_identified_target(spec;
    scale_identification = :geometric_mean_one,
    location_identification = :zero_mean_population,
    logit_scale = 1.7,
    log_loading_sd = 0.25)
fitted = fit(target; chains = 4, warmup = 1000, ndraws = 1000, seed = 20261122)
qualify(fitted)
posterior_summary(fitted; scale = :model, interval = 0.90)
contrast(fitted; facet = :standardized_loading, left = "I2", right = "I1", dimension = 1)
```

See [Multiplicative scale identification](model-equations.md#multiplicative-scale-identification)
for the response kernel, Helmert pure-item log-loading basis, and
standardized-loading identity.

## Joint ratings

This model is included in this snapshot; see the [workflow guide](joint-ratings.md).

```@docs
BayesianMGMFRM.Models.JointRatings
BayesianMGMFRM.Models.JointRatings.contract
BayesianMGMFRM.Models.JointRatings.model
BayesianMGMFRM.Models.JointRatings.fit
BayesianMGMFRM.Models.JointRatings.verified_stan
BayesianMGMFRM.Models.JointRatings.load_result
BayesianMGMFRM.Models.JointRatings.save_result
BayesianMGMFRM.Models.JointRatings.report
BayesianMGMFRM.Models.JointRatings.contrast
BayesianMGMFRM.Models.JointRatings.predict
BayesianMGMFRM.Models.JointRatings.score
BayesianMGMFRM.Models.JointRatings.save_report
```

## Recovery planning

See [Plan a rating study](design-planning.md) for score-free inputs, actual-score
binding, saved-fit review and complete-outcome accounting.

```@docs
BayesianMGMFRM.Models.RecoveryPlanning
BayesianMGMFRM.Models.RecoveryPlanning.contract
BayesianMGMFRM.Models.RecoveryPlanning.prepare
BayesianMGMFRM.Models.RecoveryPlanning.prepare_sbc
BayesianMGMFRM.Models.RecoveryPlanning.prior_input
BayesianMGMFRM.Models.RecoveryPlanning.bind_prior_draw
BayesianMGMFRM.Models.RecoveryPlanning.generator_input
BayesianMGMFRM.Models.RecoveryPlanning.bind_observations
BayesianMGMFRM.Models.RecoveryPlanning.observation_table
BayesianMGMFRM.Models.RecoveryPlanning.bind_data
BayesianMGMFRM.Models.RecoveryPlanning.review_fit
BayesianMGMFRM.Models.RecoveryPlanning.summarize_recovery
BayesianMGMFRM.Models.RecoveryPlanning.review_sbc_fit
BayesianMGMFRM.Models.RecoveryPlanning.summarize_sbc
BayesianMGMFRM.Models.RecoveryPlanning.ledger
BayesianMGMFRM.Models.RecoveryPlanning.record_stage
BayesianMGMFRM.Models.RecoveryPlanning.relocate_ledger
BayesianMGMFRM.Models.RecoveryPlanning.review
```

## Rater drift fitting and reports

`BayesianMGMFRM.Models.RaterDrift` provides regular-grid input,
fitting, original-environment native restoration, computed reports and descriptive
static/RW1 comparison. See [Rater Drift: Fitting, Static Comparison and Saved Results](rater-drift.md)
for the full API reference and its fitting/interpretation limits.

## Three-outcome saved results

Use [input inspection](data-validation.md#three-outcome-input) to check a labelled
9/9/2 no-state input before analysis. The [fitting guide](fitting.md#three-outcome-fitting)
connects an explicit reference prior, plan, four-chain fit and native restoration.

See [Read a saved three-outcome analysis](api-saved-reporting.md#three-outcome-saved-reports)
for the computed-report boundary, conditions and warning-preserving workflow.

```@docs
BayesianMGMFRM.Models.ThreeIndicator
BayesianMGMFRM.Models.ThreeIndicator.contract
BayesianMGMFRM.Models.ThreeIndicator.inspect_input
BayesianMGMFRM.Models.ThreeIndicator.prepare
BayesianMGMFRM.Models.ThreeIndicator.fit
BayesianMGMFRM.Models.ThreeIndicator.load_fit
BayesianMGMFRM.Models.ThreeIndicator.summarize
BayesianMGMFRM.Models.ThreeIndicator.load_report
BayesianMGMFRM.Models.ThreeIndicator.report
BayesianMGMFRM.Models.ThreeIndicator.save_report
```

## Concurrent three-outcome study

See [the two-study input, mathematics, fitting and probability-contrast guide](concurrent-three-outcome.md).

```@docs
BayesianMGMFRM.Models.ThreeIndicator.ConcurrentPrior
```

## Observed-group rater severity

See [the model, input and interpretation guide](rater-group-effects.md).

```@docs
BayesianMGMFRM.Models.RaterGroupEffects.Prior
BayesianMGMFRM.Models.RaterGroupEffects.model
BayesianMGMFRM.Models.RaterGroupEffects.design
BayesianMGMFRM.Models.RaterGroupEffects.contract
BayesianMGMFRM.Models.RaterGroupEffects.target_identity
BayesianMGMFRM.Models.RaterGroupEffects.fit
BayesianMGMFRM.Models.RaterGroupEffects.report
BayesianMGMFRM.Models.RaterGroupEffects.contrast
BayesianMGMFRM.Models.RaterGroupEffects.category_report
BayesianMGMFRM.Models.RaterGroupEffects.category_predictive_check
BayesianMGMFRM.Models.RaterGroupEffects.save_result
BayesianMGMFRM.Models.RaterGroupEffects.load_result
BayesianMGMFRM.Models.RaterGroupEffects.save_report
```

See the [Correlated3D API](correlated-3d.md#API) for the separate three-trait model, generator, fitter, named reports and source-bound persistence.

