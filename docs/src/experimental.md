# [Model Extensions](@id Experimental-Models)

!!! note "Version 0.2.0"
    Use the [matching source and installation instructions](installation.md).
    Each model guide gives its design requirements and interpretation limits.

**Choose the model before its controls.** Use [additive facets](additive-facets.md)
for additional scalar main effects; the fixed-coefficient sections here for
separate traits; [joint ratings](joint-ratings.md) for shared-response effects;
and [star association](star-association.md) for mixed-support event association.
[Scope](scope.md) lists the admitted combinations. The sections below are separate
recipes: their specifications, priors and saved results are not interchangeable.

`BayesianMGMFRM.Models` is the module that holds the specialized interfaces
below. It was previously named `BayesianMGMFRM.Experimental`; that name remains
an alias of the same module, so existing code and saved results keep working.
The module name does not state a support tier. Each route reports its own tier,
and the [scope table](scope.md) lists it with the route's limits.

For the scalar item-discrimination × rater-consistency GMFRM, use `fit(spec)`
with Julia NUTS or CmdStan; `Models.fit(spec)` calls the same estimator. The
default fixed-Q MGMFRM uses `mfrm_spec(data; q_matrix, prior = :default)` and
`fit`, described in [Bayesian Fitting](fitting.md). It is supported for
estimation inside the design regime that `validate_design` checks before
fitting; see [support tiers for fixed-Q MGMFRM](#Support-tiers-for-fixed-Q-MGMFRM).
Choose a model by its response structure, priors and available operations.

For user-named additive scalar facets (such as prompt, occasion, or rating session),
see [User-Named Additive Facets](additive-facets.md).

For simultaneous multi-criterion ratings of the same produced response or rating
event, `Models.joint_rating_spec(...; association = :none | :uniform | :star)`
and `Models.fit` connect three bounded routes:
[Shared-response Joint Ratings](joint-ratings.md) (`Models.JointRatings`),
[Paired Ordinal Association](ordinal-association.md) (`Models.JointRatings.OrdinalAssociation`),
and [Star-Factorized Multi-Criterion Association](star-association.md) (`Models.StarAssociation`).
Domain-Scoped operations cover within-criterion contrasts on the shared-response model and the common adjacent log odds ratio on the paired ordinal model when their allocation checks pass. Star association remains Experimental.
For two-study 9/9/2 ratings with a binary exact-match indicator, see
[Concurrent Three-Outcome Study](concurrent-three-outcome.md) (`Models.ThreeIndicator`).
For heterogeneous speaking and performance events mixing ordinal, bounded
`[lo, hi]` slider, and correct-count outcomes (including partial-outcome
missingness, matrix-driven owner loadings, and new-owner prediction), see
[Mixed-Outcome Speaking Models](mixed-outcomes.md) (`mfrm_spec(...; outcomes = ...)`).

For scalar rater-mechanism and longitudinal extensions, see
[Group Differences in Rater Severity](rater-group-effects.md) (`Models.RaterGroupEffects`),
[Criterion Collapse](criterion-collapse.md) (`Models.CriterionCollapse`), and
[Rater Drift: Fitting, Static Comparison and Saved Results](rater-drift.md) (`Models.RaterDrift`).

## Support tiers for fixed-Q MGMFRM

The response equation follows Uto (2021), Eq. 6, restricted to a declared
fixed Q matrix. The package adds the scale identification, priors and
estimated ability SDs, and the tier depends on those choices:

| Configuration of `fit(mfrm_spec(data; q_matrix, prior = :default))` | Tier |
| --- | --- |
| `scale_identification = :geometric_mean_one` (default) or `:anchor_item`; pure Q with at least two pure items per dimension; additive aggregation; two dimensions, independent or `correlation = :lkj`; item or rater steps; `logit_scale = 1.7` (default) or `1.0` | Supported for estimation when `validate_design(target).domain_scoped_regime.regime_passed` is `true` |
| Three dimensions | Experimental: with the default sampling budget, 43 of 50 standard three-dimensional fits met all convergence checks; the remaining seven had R-hat above 1.01 |
| Cross-loaded items, including `aggregation = :softmin` | Experimental. The two-skill comparison below measures prediction for a known rater on two cross-loaded items. |
| One dimension or prior-only scale identification | Experimental |


For **explicit priors**, the following Julia estimation operations are
Domain-Scoped. The design must pass validation, with pure fixed Q, at least two
items per dimension, every person observed in every dimension, connected
dimension subgraphs, at least two raters and at least three declared categories.

| Model and prior | Pre-fit check |
| --- | --- |
| Two independent dimensions, explicit `GeneralizedPrior` or `NormalizedMGMFRMPrior` (exchangeable or source) | `validate_design(spec; prior).domain_scoped_regime` |
| Two correlated dimensions, `Models.correlated(spec; lkj_eta)` and explicit `GeneralizedPrior` | `validate_design(model; prior).domain_scoped_regime` |
| Dedicated `Correlated3D` model, exchangeable normalized scales, unit marginal SDs and explicit LKJ shape | `validate_design(target).domain_scoped_regime` |

Inspect `.passed` and `.reasons` for the actual data. The prior scales define the
ability unit on these routes. Assess their influence on loading intervals. For
example, under the normalized prior with log-loading SD 0.25, only 1 of 32
intervals covered a generating loading of 0.35 in a low-loading condition.
The dedicated three-trait model reports marginal and partial correlations
separately. Its numerical precision evidence applies to the studied panel.

`BayesianMGMFRM.ScaleIdentifiedMGMFRM.support_tier(target)` returns the tier
and the reasons for an experimental classification. "Supported for
estimation" means that the package implements the declared probability model,
identification and priors, matches a separately written Stan implementation
of the same density and gradient, reports convergence warnings, and saves and
reopens results in Julia and R. It does not guarantee parameter recovery,
interval coverage or model choice for a particular rating design. Check
convergence and prior sensitivity for your data.

### Stress test of the default route (2026-11-29)

Eight scenarios of 50 simulated datasets each were fitted with four chains of
1,000 warm-up and 1,500 retained draws. The base design had 60 examinees, 6
raters (3 per examinee), 4 criteria in two dimensions, 5 categories and a
true correlation of 0.40. All 600 fits returned finite estimates.

| Scenario | Fits meeting all convergence checks | What to take from it |
| --- | --- | --- |
| Generated with multiplier 1.0, fitted with 1.7 and 1.0 | 49 and 48 of 50 | Held-out expected scores were the same (difference −0.0005, 95% CI −0.0012 to 0.0002). With estimated ability SDs the multiplier changes the units of abilities, locations, ability SDs and standardized loadings by 1.7. Report which value you used. |
| Extreme rater consistency (0.24 to 3.07) | 50 | Intervals for the two most extreme raters covered the truth in 15 and 34 of 50 datasets under the default log-consistency prior SD 0.35. With SD 1.0 this rose to 40 and 45. Compare the two priors when raters may differ strongly. |
| Two raters per examinee | 50 | No change from the base design. |
| Abilities 1.5 logits above the criteria (48% top category) | 49 | Ability means were overestimated by 0.07 and 0.10. |
| Ability SD 2.5 | 46 (`:geometric_mean_one`), 49 (`:anchor_item`) | With `:anchor_item`, the weakest criterion was the anchor, so the other relative loadings were large and the default log-loading prior shrank them (free-loading coverage 0.83; 0.96 with prior SD 1.0). Estimates depend on the chosen anchor. |
| Raters using categories differently | 50 (item steps), 49 (rater steps) | Item-owned steps misstated rater severity (the contrast between the most and least severe raters was covered in 31 of 50 datasets) and predicted held-out ratings worse (RMSE +0.092). Use `steps = :rater` when raters may use the scale differently. |
| Three dimensions, 90 examinees | 43 | Correlations were shrunk toward zero by 0.05 to 0.07. |
| 150 examinees, 8 raters, 3 criteria per dimension | 49 | Person, loading and correlation coverage 0.94 to 0.96. |

CmdStan sampling of the package's Stan program agreed with Julia within Monte
Carlo error on 24 datasets from four scenarios (largest standardized
difference 2.97 across 264 comparisons). Changing row order, relabeling
examinees, raters and criteria, saving and reopening, and reading the portable
handoff in R left the results unchanged.

## Boundary

Use [Scope and Releases](scope.md#Current-Support) to choose a model, prior and
backend together. Documented result types cover several distinct policies;
the type count is not the number of fitted models. The
[current evidence summary](scope.md#current-scientific-evidence) separates
implementation checks, recovery findings and the designs covered by those studies.

Calling `Models.fit(spec)` directly on a model specification supports these five structural configurations:

- fixed-coefficient multidimensional MFRM with at least two dimensions, fixed Q
  coefficients, item-specific partial-credit steps and identity latent correlation;
- two-dimensional between-item MFRM with fixed coefficients and an estimated
  population correlation, selected with `Models.correlated(spec)`;
- one-dimensional source-aligned scalar GMFRM with positive item/task
  discrimination multiplied by positive rater consistency, with rater-specific
  steps (default) or a single shared step vector;
- fixed-Q confirmatory MGMFRM with one or more dimensions, item-specific
  partial-credit steps, and fixed identity latent correlation; an explicit
  one-column Q selects the unidimensional restriction of this kernel;
- two-dimensional between-item MGMFRM with estimated positive loadings, rater
  consistency and population correlation, selected with `Models.correlated(spec)`
  and an explicit `GeneralizedPrior`. Its workflow covers summaries, diagnostics,
  MCSE, prior/conditional posterior prediction, manual fit caches and report/figure bundles.

The [matched-dimension example](common_prediction_comparison.md#Matched-dimensionality-comparison)
aligns one-dimensional and between-item MGMFRM response/prior conventions.
Its one-dimensional model differs from the rater-step scalar GMFRM above;
see the [equations](model-equations.md#One-versus-multiple-dimensions-under-the-same-kernel).

All five reject anchors and fitted DFF terms. Broader discrimination structures, rating-scale fixed-Q MGMFRM and exploratory or rotated loadings remain outside these fitting routes.
For three pure-Q traits, [Correlations among Three Traits](correlated-3d.md)
(`Models.Correlated3D`, also accessible via `Models.correlated(spec; scales = ...)`
on a 3D pure-Q `mfrm_spec`) admits its restricted three-trait normalized exchangeable model.

The [D1 slope restriction](#Matched-fixed-and-estimated-item-slopes) and
[mean-profile prior](#Fixed-location-and-step-mean-profiles) refine the independent
MGMFRM route and have narrower restrictions. Both require raw-coordinate Julia
AdvancedHMC fitting and return `NormalizedMGMFRMFit`. They do not inherit
CmdStan support from the unwrapped family. Use the wrapper-specific
`surface_contract(model; prior)` and inspect the saved `fit_metadata`.

The compatibility selector `discrimination = :none` on MGMFRM means that no
broader generic discrimination family is selected. The kernel still
estimates positive item-by-dimension discriminations at the active cells of
the fixed Q-matrix.

Likewise, the GMFRM compatibility selector `discrimination = :rater` does not
mean that item/task discrimination is absent. Its source-aligned kernel uses
the effective multiplier `L * item_discrimination[i] * rater_consistency[r]`.
Set `source_logit_scale` to a finite positive value (default 1.0). With
`thresholds=:partial_credit`, each rater has a step vector shared across
items and persons. With `thresholds=:rating_scale`, all raters share one
vector. Each vector has a fixed zero baseline, `K - 2` free steps and
a final step reconstructed to center the adjacent-category steps. The effective response-scale spacing also depends
on the item-by-rater discrimination product.

Inspect the executable contract before building a workflow:

```julia
using BayesianMGMFRM
using BayesianMGMFRM.GlassBox
using BayesianMGMFRM.Legacy
using Random

contract = BayesianMGMFRM.Models.surface_contract()
contract.families.mfrm
contract.families.mgmfrm
contract.families.gmfrm
contract.candidate_surfaces.mgmfrm_free_latent_correlation_2d
```

## Matched fixed and estimated item slopes

The [matched comparison guide](common_prediction_comparison.md#Matched-fixed-versus-free-item-slopes)
connects this specification to K-fold preparation, saved scores, numerical error
and an explicitly unresolved model-choice result when evidence is insufficient.

Use `Models.slope_restriction` to compare item slopes while keeping the
threshold owner, coefficient placement, scale constant and shared priors fixed.
This first implementation uses one ability dimension, item-specific steps and
rater consistency fixed at one in **both** models. It does not switch to the
rater-step scalar GMFRM.

```julia
E = BayesianMGMFRM.Models
base = mfrm_spec(data; family=:mgmfrm, dimensions=1,
    thresholds=:partial_credit, q_matrix=trues(length(data.item_levels), 1))
fixed = E.slope_restriction(base;
    item_slopes=:fixed_one, rater_consistency=:fixed_one)
free = E.slope_restriction(base;
    item_slopes=:estimated_positive, rater_consistency=:fixed_one)
prior = E.NormalizedMGMFRMPrior(; prior_model=:exchangeable,
    person_sd=0.8, item_sd=0.9, rater_sd=0.6, step_sd=0.7,
    log_discrimination_sd=0.3, log_consistency_sd=0.4)
# Illustrative prior inputs, not a recommendation for your data.
check = E.prior_predictive_check(free; prior, ndraws=100)
layout = E.surface_contract(free; prior)
# Choose and check an adequate sample budget for the actual application.
fit = E.fit(free; prior, backend=:advancedhmc,
    chains=4, warmup=1000, ndraws=1000, seed=4137)
diagnostics(fit)
posterior_mcse(fit)
save_fit_cache("estimated-slopes.jls", fit)
reopened = load_fit_cache("estimated-slopes.jls")
fit_metadata(reopened).loading_policy  # :estimated_positive
```

The adjacent-category log odds are
`1.7*(a[i]*theta[p] - b[i] - r[j] - t[i,k])`. Fixed-one slopes give a PCM
likelihood after rescaling every location, step and corresponding prior SD by
1.7. Setting `a=1` alone does not match the package's unit-logit MFRM prior.
The intercept `b[i]` and the ratio `b[i]/a[i]` are different quantities.
Proper zero-centered priors anchor location and scale; this is not
likelihood-only identification.

Fixed coefficients are removed from the sampled vector and reconstructed as
one in model summaries. Their zero-width intervals express an imposed
constraint; they do not demonstrate estimation precision. MCSE and diagnostic
outputs distinguish structurally fixed values. The required log-consistency SD
is inactive for this wrapper, and the log-discrimination SD is also inactive
when item slopes are fixed. Reports mark these inputs inactive. Changing an
inactive input does not change the posterior density, although the declared
input is retained in the saved model record. Do not use a near-zero prior SD
as a replacement for a fixed coefficient.

Raw initial values and saved draws contain only free parameters, in
`layout.raw_parameter_names` order. The saved target identity includes the
coefficient policy. Manual caches and report bundles preserve it after reload;
a fixed-slope result is rejected when supplied to a free-slope refit request.
Both models use `NormalizedMGMFRMFit`, so distinguish them by metadata, not by
result type. Existing unwrapped normalized MGMFRM keeps its original meaning.

For predictive model comparison, prepare the same split with
`BayesianMGMFRM.prediction_refit_plan(fixed, split; prior, dataset_id, observation_ids)`
and the corresponding call for `free`. Fit every training request, score with
`prediction_fold_observations`, aggregate with `prediction_kfold` and compare
with `compare_kfold_predictions(...; comparison_axis=:model)`. Keep failed
folds and sampling warnings. Full-data estimates or a short example fit do not
establish which model predicts better.

The callable [matched-slope workflow](examples.md#Matched-item-slope-workflow)
exercises fitting, saving and reopening both policies. This API currently
supports Julia/AdvancedHMC and raw coordinates. CmdStan fitting, transformed
sampling coordinates, source priors, correlations, higher dimensions, anchors
and automatic request caching are rejected. Separate native Stan density checks
support the equations; they are not a public CmdStan fitting route. Small pilots
remain numerically unqualified and do not establish recovery, SBC calibration,
a default coordinate choice or empirical model-selection performance.

## Fixed location and step mean profiles

The D1 `slope_restriction` route defaults to `ad_backend=:auto` in
`Models.fit`. It selects the validated analytic gradient for fixed-one
or estimated-positive item slopes with rater consistency fixed at one,
including the fixed mean profiles below. Eligibility follows the actual model,
prior and declared category/constraint layout. It does not infer a different
model from the number of rows, observed categories or a preliminary fit.
Other model routes retain their existing defaults; no automatic benchmark or
search across estimators is run. Once `model` and its explicit `prior` are prepared:

```julia
selection = Models.surface_contract(model; prior).gradient_selection
# (requested = :auto, selected = :analytic, reason = :validated_d1_analytic_score)
fit = Models.fit(model; prior,
    chains=4, warmup=1_500, ndraws=4_000, progress=SamplingProgress())
fit_metadata(fit).sampler_controls.ad_backend # :analytic
```

Explicit `ad_backend=:ForwardDiff` and `:analytic` requests override the default.
The prior, chain settings, precision criteria and saved parameter chart remain
unchanged. Invalid configurations and numerical errors are reported without
silently switching methods. The analytic score is specific to this D1 wrapper;
it does not add analytic gradients to every MGMFRM or JointRatings model.

For this D1 route, fitting, diagnostics and cache restoration check observation
log likelihoods one draw at a time. They retain per-draw totals and all
nonfinite-value warnings without requiring a full draw-by-observation matrix.
Raw and constrained parameter draws are still needed for their diagnostics.
Explicit prediction calls continue to return the requested observation and
category arrays; those outputs can still be large. This memory change does not
alter the model, prior, sampling accuracy, cache format or precision criteria.

**Fixed-mean option:** `Models.MeanProfilePrior` adds explicit fixed means
on the independent D1, item-owned PCM route with item slopes and rater
consistency both fixed at one. This snapshot includes the option. Other models retain their
existing priors; this is neither a scalar MFRM prior replacement nor a learned
population distribution.

A mean profile separates two questions: where a reference person's ratings lie
on the category ladder, and how the adjacent transitions are arranged. Person
and rater prior means stay zero. An item's mean difficulty sets its location;
its K-1 step means sum to zero and describe shape. There is no extra free common
location mean. The numerical values below are illustrations, not selected
priors for Chopin or another dataset.

```julia
using Random
E = BayesianMGMFRM.Models
# `fixed` is the fixed-one model constructed in the preceding section.
base_prior = E.NormalizedMGMFRMPrior(; prior_model=:exchangeable,
    person_sd=.8/1.7, rater_sd=.6/1.7, item_sd=.5/1.7,
    log_discrimination_sd=.3, log_consistency_sd=.4, step_sd=.3/1.7)
# Dictionaries must name every actual item; example with item IDs 1 and 2,
# and declared categories 0, 1, 2:
profile_prior = E.MeanProfilePrior(fixed, base_prior;
    item_means=Dict(1 => -.2, 2 => .3),
    step_means=Dict(1 => [-.5, .5], 2 => [-.8, .8]),
    category_levels=0:2, units=:unit_logit)
check = E.prior_predictive_check(fixed; prior=profile_prior,
    ndraws=100, rng=Random.MersenneTwister(21))
```

The category order is checked against the complete declared ladder, including
unused categories. Each vector has K-1 transition means; omit the structural
baseline. Binary responses have only the zero step mean. Missing/extra item IDs,
wrong category order, nonfinite means and noncentered step vectors are rejected.
Saved results store means in the model's raw units together with their IDs.
`units=:unit_logit` divides the supplied means by 1.7; it does **not** convert
base-prior SDs, so the example converts those explicitly. `units=:raw` supplies
means directly on the same scale as the base SDs.

For H=K-1, steps have mean m and residual covariance
`step_sd^2 * (I - ones(H,H)/H)`. Residuals are exchangeable; the full step prior
with unequal means is not. Its marginal SD is `step_sd*sqrt((H-1)/H)` and its
pairwise contrast SD is `sqrt(2)*step_sd` when H>1. The profile remains a soft
Gaussian law: **ordered means do not forbid threshold reversals**. No sorting,
truncation or hard-order normalization is applied.

At fixed reference ability and severity zero, a positive reference probability
vector q corresponds to unit-logit location
`eta0=(log(q[end])-log(q[1]))/(K-1)`, item mean `-eta0`, and step means
`eta0 .- diff(log.(q))`. These are probabilities at the means, not averages over
the joint prior. Check joint prior predictions rather than treating a chosen
q, a centered score mean or an ordered mean profile as adequate calibration.
Do not derive q from heldout outcomes and then call the resulting comparison
out of sample.

Pass `prior=profile_prior` to the existing `Models.fit`, prior prediction
and common K-fold refit-plan APIs. Reports, target identities and manual fit
caches retain the profile. Julia raw-coordinate fitting is supported; CmdStan
fitting, automatic caches, free slopes, correlation, additional dimensions,
other threshold owners and learned profile hyperparameters are unavailable.
Saved posterior comparisons admit `prior_sensitivity(...; vary=:mean_profile)`
for changes in item/step means and `item_sd`/`step_sd`, with all other prior
fields and the model/data held fixed. See [prior sensitivity](prior-sensitivity.md).
The prior-predictive comparison wrapper remains limited to loading-SD changes;
use explicit per-profile prior predictions for this option.
Statistical acceptance, recovery/SBC and an application-specific prior choice
remain separate from this API's operation checks. The
[callable example](examples.md#Mean-profile-prior-example) constructs a complete
artificial model without starting a sampler.

## Settings and help

Keep model choices, prior assumptions, computational controls and prediction
targets explicit. The current interfaces accept ordinary keyword arguments;
the common prediction and recovery APIs are included, with model-specific support;
they do not provide a universal configuration object. The following separates choices that change the target
from choices that control computation or presentation.

| Choice | Current entry and meaning | What to check |
| --- | --- | --- |
| Data/model | `FacetData`, `mfrm_spec`: roles, category order, thresholds, dimensions and Q; `Models.correlated` where supported | Q rows follow `data.item_levels`. Metadata such as `task` does not silently add a fitted effect. A changed model needs its own evidence |
| Prior | An explicit supported prior, such as `Models.NormalizedMGMFRMPrior` with all scales | Free-coordinate SD, zero-sum kernel SD and transformed-effect SD differ. Fixed input scales are not learned population variances; a value in an example is not a recommended default |
| Computation | `Models.fit`: backend, seed, chains, warmup, retained draws, target acceptance, depth and supported sampling coordinates | Record settings and actual diagnostics/MCSE. More draws do not repair a changed target. Current normalized CmdStan requires raw coordinates; the transformed-coordinate comparison is future work |
| Prediction/evaluation | Native prediction methods; opt-in common adapter with dataset/observation IDs and explicit criterion names | Known fitted rows, heldout rows and unknown levels are different targets. Common criteria require all retained draws; a plotting subset cannot be passed as a full likelihood sample |
| Output | `save_fit_cache`/`load_fit_cache`, `fit_report` and `save_fit_report_bundle` | Preserve model/prior metadata and warnings. Assess convergence and model fit before interpreting a complete report. Automatic request caching has narrower type coverage than manual save/reload |

In Julia's help mode, inspect `?BayesianMGMFRM.Models.fit` and
`?BayesianMGMFRM.Models.NormalizedMGMFRMPrior`. In a script or notebook:

```julia
@doc BayesianMGMFRM.Models.fit
@doc BayesianMGMFRM.Models.NormalizedMGMFRMPrior
@doc posterior_mcse
```

Start with the [normalized-prior walkthrough](examples.md#Explicit-normalized-prior-MGMFRM-workflow)
for fitting, diagnostics and saved reports, and the
[saved prediction and recovery guide](common_prediction_comparison.md)
for common comparison, K-fold scoring, named recovery and their limitations. Use those guides to check the prior and which facet levels are represented
in the prediction task before interpreting a comparison.

## Fixed-coefficient multidimensional MFRM

Use `mfrm_spec(data; family = :mfrm, dimensions = 2, q_matrix,
dimension_labels, thresholds = :partial_credit)` followed by
`BayesianMGMFRM.Models.fit(spec; backend = :advancedhmc)` or
`backend = :cmdstan`. Q rows follow `data.item_levels`. Multiple active cells in a row give
an additive, compensatory within-item sum. Q is fixed, not estimated. Review
`q_matrix_validation(spec)` for coverage and identification warnings, including
dimensions with no single-loading indicators; an admitted Q is not evidence
of statistical identification or recovery.

`BayesianMGMFRM.Legacy.MFRMPrior` sets independent zero-centered normal priors on the free unit-logit
coordinates. Person and item locations are prior-anchored; rater severities sum
to zero. Active Q coefficients and rater consistency are one; latent correlation
is identity. Item steps have a first zero step, `K - 2` free steps and a final
step reconstructed so the remaining steps sum to zero. This declared free-coordinate
density needs no Jacobian adjustment and has no 1.7/1.702 multiplier.

### Prior scales, facet labels and locations

With the default `BayesianMGMFRM.Legacy.MFRMPrior`, `rater_sd` and `step_sd` describe the **free-coordinate** standard deviations.
They are not common marginal standard deviations of all reconstructed effects.
With `R` raters, the first `R-1` severities have prior variance `rater_sd^2`,
while the last has variance `(R-1)*rater_sd^2`. For three raters, their prior
SDs are therefore `rater_sd`, `rater_sd`, and `sqrt(2)*rater_sd`. The last
severity is negatively correlated with every free severity.

The reconstructed rater is `data.rater_levels[end]`; facet levels are sorted
by label. Reordering data rows preserves that choice. Renaming rater IDs can
change it and, when `R>2`, can change the prior and posterior even if the rating
design and likelihood are otherwise equivalent. Preserve facet IDs when
reproducing an analysis. This default prior is not exchangeable over all raters
when `R>2`; a zero-sum constraint alone does not provide exchangeability.

For each item's `K` stored step contributions, the first is zero, `K-2` are
independent normals with SD `step_sd`, and the last is their negative sum with
variance `(K-2)*step_sd^2`. Both steps are zero for binary responses. The
nonbaseline steps are dependent; their prior does not require ordered
thresholds. Response categories still have their declared order, so permuting
step positions generally changes response probabilities.

Here the two stored binary contributions mean the structural baseline zero
and the sole transition offset, also fixed to zero; there are not two binary
thresholds. The scalar reference-rater route has different location constraints;
see the [route comparison](model-equations.md#Fixed-coefficient-routes-and-their-priors).

Person and item locations are **prior-anchored**. Adding the same dimension
vector `c` to each person's abilities and adding `dot(Q[i,:], c)` to each item's
difficulty leaves the likelihood unchanged. The zero-centered priors determine
locations along that direction. Fixed Q coefficients do not remove this
location freedom, and finite posterior intervals do not by themselves establish
identification from the data. `person_sd` is a fixed population-prior scale;
the correlated model below estimates rho while keeping both marginal ability
SDs fixed. These conventions apply to both backends.

For a between-item model (one active dimension per Q row), inspect the means
of the fitted persons and items alongside their difference:

```julia
checks = diagnostics(fit_result)
checks.location_rows      # named dimensions, rank-normalized R-hat, bulk/tail ESS
checks.location_summary   # separate from the parameter/sampler summary

using CairoMakie
fig = BayesianMGMFRM.plot_diagnostics(fit_result; view = :location, dimension = 2)
save("location-diagnostics.pdf", fig)
# Include the same figure in a saved report bundle:
save_fit_report_bundle("report", fit_result;
    figures = (; diagnostics = (; view = :location, dimension = 2)))
```

Each mean equally weights the fitted facet levels, regardless of how many
ratings they received. These are finite-panel summaries, not estimated
population means. The ability-minus-item mean cancels a joint shift of ability
and item locations. It can mix well even when the separate means mix slowly;
review both before interpreting location estimates. This calculation imposes
no centering constraint on the model.

`fit_report(fit_result)` includes `diagnostics.location_rows`, an explanation
and a warning when these additional checks need review. They also appear in
public, Markdown, JSON and table exports. The existing parameter/sampler
`summary` is preserved, so inspect `location_summary` as well. All retained
draws and the saved diagnostic thresholds are used, including after
`load_fit_cache`, for either backend. Within-item and mixed Q return
`location_status = :unsupported` with a reason; `view = :location` rejects
those models. Individual-coordinate diagnostics remain available.

### Exchangeable rater prior

When every rater should have the same prior severity distribution regardless of
their ID, explicitly select `Models.ExchangeablePrior`. For example:

```julia
prior = BayesianMGMFRM.Models.ExchangeablePrior(
    rater_kernel_sd = 0.4, person_sd = 0.7, item_sd = 0.6, step_sd = 0.5)
check = BayesianMGMFRM.Models.prior_predictive_check(spec;
    prior, ndraws = 1000, rng = MersenneTwister(42))
fit_result = BayesianMGMFRM.Models.fit(spec; prior, backend = :advancedhmc)
save_fit_cache("exchangeable-fit.jls", fit_result)
restored = load_fit_cache("exchangeable-fit.jls")
```

The same prior supports `correlated(spec)` and `backend = :cmdstan`. The full
zero-sum severity vector has covariance `rater_kernel_sd^2 * (I - 11'/R)`.
Every rater's marginal SD is `rater_kernel_sd * sqrt((R-1)/R)`; any pairwise
contrast has SD `sqrt(2) * rater_kernel_sd`. Thus with three raters and kernel
SD 0.4, each marginal SD is about 0.327 and contrast SD about 0.566. Kernel SD
is required and is **not** `BayesianMGMFRM.Legacy.MFRMPrior.rater_sd`; copying that value selects a
different prior, rather than matching the old marginal or contrast variances.

The free severities are dependent under this normalized joint prior. No extra
Jacobian is needed for the deterministic last-rater reconstruction. Ability,
item and free-step prior meanings and location constraints stay as described
above. For correlated abilities, the LKJ prior and Fisher-z Jacobian also apply.
These scales remain fixed inputs, not learned variance components.

Both backends return `Models.ExchangeableMFRMFit`, supporting the same
summaries, diagnostics, plots and manual cache operations. Reports default to
reader-facing output and preserve kernel, marginal and contrast scales. Old
saved fits retain their original priors; selecting this prior requires a new
fit. Scalar MFRM, GMFRM and MGMFRM do not accept it.

### Fitting and saved results

With `BayesianMGMFRM.Legacy.MFRMPrior`, both backends return `Models.MultidimensionalMFRMFit`. Warmup telemetry is
recorded by default; set `record_warmup = false` to omit it. The common default
is 100 warmup and 100 retained draws per chain, with two chains. These are
computational defaults, not evidence of adequate MCMC precision.

Use `diagnostics(fit)`, `posterior_summary(fit)` and
`BayesianMGMFRM.direct_posterior_summary(fit)` for free and reconstructed
coordinates; `fit_metadata(fit)` records the prior, backend and target identity.
`save_fit_cache`/`load_fit_cache` and `save_fit_report_bundle` support this result,
including named-dimension figures. See the [runnable example](examples.md#Fixed-coefficient-multidimensional-MFRM).
Automatic request caching and `Models.preview` remain limited to
GMFRM/MGMFRM. Prior prediction also supports this MFRM model; inspect its design with
`getdesign(spec; preview = true)`. Stable `fit(spec)` does not accept it.

After reviewing convergence, quantify the Monte Carlo error of reported values
directly from the fit or a reloaded cache:

```julia
precision = posterior_mcse(fit_result; probabilities = (0.025, 0.5, 0.975))
ability_precision = filter(row -> row.block == :person && row.dimension == 1, precision)
```

This works for independent and correlated models, either rater prior, and both
backends. The default includes reconstructed rater severities and item steps,
with `block`, `dimension_label`, `fixed` and `derived` fields for selection.
Locations use unit logits, fixed coefficients are dimensionless, and estimated
rho uses the correlation scale. Use `parameter_space = :raw_unconstrained` for
free coordinates; the correlation coordinate is then Fisher z. Fixed quantities
have zero MCSE; fewer than two chains or fewer than ten draws per chain leave
nonfixed MCSE unavailable. An available MCSE estimates computation error, not
posterior uncertainty or convergence, and applies no universal precision cutoff.
User-defined contrasts still use the documented matrix method.

## Correlated ability dimensions

When the two abilities may be related in the population, select that model
explicitly. Starting from a two-dimensional MFRM `spec` as above:

```julia
model = BayesianMGMFRM.Models.correlated(spec; lkj_eta = 2)
BayesianMGMFRM.Models.surface_contract(model)
result = BayesianMGMFRM.Models.fit(model;
    backend = :advancedhmc, prior = BayesianMGMFRM.Legacy.MFRMPrior(), seed = 42)
diagnostics(result) # Review R-hat, ESS and sampler warnings before interpretation.
BayesianMGMFRM.direct_posterior_summary(result)
save_fit_cache("correlated-fit.jls", result)
restored = load_fit_cache("correlated-fit.jls")
save_fit_report_bundle("correlated-report", restored)
# With CairoMakie loaded:
# BayesianMGMFRM.plot_posterior(restored; block = :latent_correlation)
```

Choose `backend = :cmdstan` for the same model on CmdStan. With `BayesianMGMFRM.Legacy.MFRMPrior`, both routes return
`Models.CorrelatedMFRMFit`. The original `spec` still denotes independent
abilities. This model requires between-item Q, at least two pure items per
dimension, and observations in both dimensions for every person. These checks
do not establish adequate information or recovery for a particular dataset.

Each person's directly estimated ability pair has a bivariate normal prior with
covariance `person_sd^2 * [1 rho; rho 1]`. The marginal standard deviation remains
a fixed input in either prior constructor. `lkj_eta` is a fixed positive integer shape for the
LKJ prior on rho, not a standard deviation. Sampling uses Fisher z with
`rho = tanh(z)` and includes `log(1-rho^2)` exactly once as the transformation
Jacobian. The covariance determinant belongs to the normal density. All other
location, step, loading and rater-consistency conventions above remain in effect.

`posterior_summary` reports the sampled Fisher-z coordinate;
`direct_posterior_summary` and correlation figures transform each draw to rho
before computing intervals. This population correlation is distinct from
dependence among posterior draws. Reports and saved report bundles default to
`view = :public`; `view = :full` retains additional reproducibility information.
The report includes rho, its interval and its diagnostics without manual draw
reshaping. Automatic request caching is unavailable.

### Inspect priors before fitting

Use the same `BayesianMGMFRM.Legacy.MFRMPrior` for prior inspection and subsequent fitting. Both the
independent `spec` and the correlated `model` above are supported:

```julia
using Random
prior = BayesianMGMFRM.Legacy.MFRMPrior(person_sd = 0.7, rater_sd = 0.4, item_sd = 0.6, step_sd = 0.5)
prior_check = BayesianMGMFRM.Models.prior_predictive_check(model;
    prior, ndraws = 1000, rng = MersenneTwister(42))
prior_check.parameter_summary  # model-scale medians and central 95% prior intervals
predictive_check_summary(prior_check; interval = 0.9)
prior_check.implication_diagnostics  # category use and facet-score ranges

using CairoMakie
save("ability-prior.pdf", BayesianMGMFRM.plot_prior(prior_check;
    block = :person, dimension = 2))
save("correlation-prior.svg", BayesianMGMFRM.plot_prior(prior_check;
    block = :latent_correlation)) # correlated model only
save("prior-predictive.pdf", BayesianMGMFRM.plot_predictive(prior_check))
```

The figures reuse the simulated draws; no posterior sampling or manual draw
reshaping is needed. For the correlated model, rho is sampled from its LKJ
prior and each person's ability pair is sampled conditional on that rho, with
fixed marginal `person_sd`. Rater and item-step sum constraints are reconstructed
draw by draw. Locations and steps use unit logits; correlation uses its own scale.
The seed is controlled by the supplied RNG and is reproducible in the same
Julia/package environment.

Assess whether the simulated ratings and facet differences are plausible for
the measurement context before choosing prior scales. The observed scores are
shown for comparison and do not update the prior. Replications use the supplied
rating rows and facet levels; they do not predict newly introduced persons,
items or raters. Plausible prior predictions do not establish identification,
posterior convergence or parameter recovery.

### Include priors in a saved-fit report

Reload either fixed-coefficient MFRM fit and request prior summaries explicitly.
The saved model, prior scales and LKJ shape determine the simulation; no
posterior fitting occurs and no prior specification needs to be repeated:

```julia
restored = load_fit_cache("correlated-fit.jls")
report = fit_report(restored; include_prior_predictive = true,
    prior_predictive_ndraws = 1000, prior_interval = 0.95,
    predictive_interval = 0.9, seed = 42)
report.prior_predictive.parameter_rows
report.prior_predictive.correlation_rows # empty for independent dimensions

using CairoMakie
save_fit_report_bundle("report-with-priors", restored;
    include_prior_predictive = true, prior_predictive_ndraws = 1000,
    prior_interval = 0.95, predictive_interval = 0.9, seed = 42,
    figures = (prior = (block = :person, dimension = 2),
               prior_predictive = (;), posterior = (block = :person, dimension = 2),
               predictive = (;)))
load_fit_report_bundle("report-with-priors") # verifies tables, text and figure files
```

Use `prior = (block = :latent_correlation,)` for the correlated model's rho
figure. `prior_interval` controls central parameter prior intervals;
`predictive_interval` controls prior and posterior rating-prediction intervals.
The default prior draw budget is 100; specify a larger value when needed for
more precise simulation summaries. Prior and posterior simulation use separate
local RNGs initialized from `seed`, so changing the prior budget does not change
posterior prediction or MCMC diagnostics. Figures use the report's exact
summaries; rendering does not simulate again. The report distinguishes prior
intervals from posterior credible intervals, and preserves MCMC warnings.
Set `include_posterior_predictive = false` to omit posterior prediction when
only the prior check is needed. Without `include_prior_predictive = true`, the
prior section is not requested and prior figure requests are rejected.

## Dimension aggregation and item structure

Keep author terminology, response algebra, and item structure separate.
[Uto (2021), Section 5](https://doi.org/10.1007/s41237-021-00144-w) calls the
model non-compensatory, but Equations 5--6 and Appendix 1 use an additive
weighted ability sum. The cited
[Yao and Schwarz (2006) publisher abstract](https://doi.org/10.1177/0146621605284537)
explicitly describes its multidimensional partial-credit model as compensatory.
This is a terminology discrepancy, not a reason to replace the published
likelihood with a probability product.

Our algebraic reading of Equation 6, with categories indexed from 1, is

```math
u_{ij}=\sum_{d=1}^{D}a_{id}\theta_{jd},\qquad
\eta_{ijrk}=1.7\alpha_r\left[(k-1)(u_{ij}-\beta_i-\beta_r)
 -\sum_{m=2}^{k}d_{im}\right],\qquad
P_{ijrk}=\frac{e^{\eta_{ijrk}}}{\sum_{h=1}^{K}e^{\eta_{ijrh}}}.
```

The empty step sum is zero, so the first logit is zero. For a fixed item with
two positive loadings, replacing abilities by
`(theta_1 + t, theta_2 - a_i1/a_i2 * t)` leaves `u_ij` and the entire category
probability vector unchanged. For example, loadings `(2, 1)` make abilities
`(0, 2)` and `(1, 0)` indistinguishable on that item. Thus the conditional
response equation has compensatory tradeoffs. Other items with different
loadings, the ability prior, and the full posterior need not be unchanged.
This result is not evidence of global nonidentification or practical validity.

In the visually checked Appendix 1 Stan code (printed page 451), also checked
against the [published Stan implementation](https://github.com/AI-Behaviormetrics/Multidimensional-GMFRM/blob/master/mult_gmfrm_uto.stan):

| Operation | Index/role |
| --- | --- |
| `dot_product` of item discrimination and person ability | Multiply each loading by its ability, then **sum over dimensions** |
| `1.7 * trans_alpha_r` | Scalar rater multiplier on the category logits |
| `cumulative_sum` of steps and category scores `0:(K-1)` | Accumulate **category steps**, not dimensions |
| Reciprocal of `prod(alpha_r)` | Reconstruct the first **rater** consistency so the full product is one; an identification constraint |
| `categorical_logit` | Softmax normalization over **response categories** |

The package Stan kernel uses an explicit loading-sum loop and reconstructs the
last rater's log-consistency as the negative sum of the free log-consistencies.
It has the same response algebra under the Q restriction, not a demonstrated
match of the complete source prior. A product of unnormalized exponentials
(`exp(sum(z)) = prod(exp(z))`) or likelihoods across observations is not a
product of dimension-specific success probabilities. For the latter distinction,
[Bolt and Lall (2003), Equations 1--2](https://doi.org/10.1177/0146621603258350)
contrast a compensatory logistic weighted sum with a non-compensatory product
of component success probabilities; that binary comparison is not an
implemented alternative ordinal kernel here.

Within/between instead describes which dimensions an item measures
([ACER ConQuest manual, Section 2.8.3](https://conquestmanual.acer.org/s2-00.html#within-item-and-between-item-multidimensionality)).
The source Appendix estimates a positive discrimination for every item-dimension
cell, without a Q mask: for `D > 1`, it is **within-item**. A small positive
loading is not a structural zero. In this package, one active cell per Q row
gives **between-item** structure; rows with multiple active cells are
**within-item**. The contract calls a combination of pure and cross-loaded
rows **mixed**; this is a finer subdivision of what the cited manual calls
within-item at test level. These labels do not establish non-compensation or
identify the model by themselves.

The contract's `source_classification` preserves the author's wording;
`algebraic_aggregation` records the weighted sum, and
`operational_compensation_status` records `:additive_compensation_where_cross_loaded`
for additive kernels.

### Choosing an ordinal aggregation rule for multi-skill rubrics

When a single rubric criterion requires multiple skills (such as reading
comprehension and writing quality in source-based writing), distinguish three
ordinal hypotheses before fitting:

1. **Additive compensatory aggregation (`aggregation = :additive`):** Weighted
   sum ``u_{pi} = \sum_{d \in D(i)} a_{id}\theta_{pd}`` (or dimension
   average with `cross_loading_average = true`). Stronger writing can offset
   weaker comprehension on the cross-loaded criterion.
2. **Partially noncompensatory graded products ([Chalmers, 2020](https://doi.org/10.1177/0146621620909898)):**
   Multiplying dimension-specific cumulative boundary probabilities limits
   trade-offs, but squaring probabilities below one also lowers expected scores
   along balanced profiles ``(\theta, \theta)`` as active dimension count increases
   (for example, dropping expected `0..4` score at `(0, 0)` from `2.000` to
   `1.164`), confounding item dimensionality with item difficulty unless
   recentered.
3. **Smooth bottleneck noncompensatory aggregation (`aggregation = :softmin`):**
   Available on cross-loaded `mfrm_spec(...; q_matrix = Q, aggregation = :softmin, prior = :default)`
   specifications:
   ```math
   u_{pi}(\kappa) = -\frac{1}{\kappa}\log\left(\frac{1}{|D(i)|}\sum_{d \in D(i)} \exp(-\kappa a_{id}\theta_{pd})\right), \qquad \kappa > 0.
   ```
   For balanced skill profiles (``a_{id}\theta_{pd} = \eta_0``), ``u_{pi}(\kappa) = \eta_0``
   identically for every ``\kappa > 0`` and any ``|D(i)|``; as ``\kappa \to 0^+``
   it recovers compensatory averaging, and as ``\kappa \to \infty`` the weakest
   required skill ``\min_{d \in D(i)} a_{id}\theta_{pd}`` governs category
   thresholds. When a rubric instead specifies a binary prerequisite gate
   followed by analytic scoring, model a two-part hurdle rather than a smooth
   ordinal bottleneck.

Separating compensatory and bottleneck rules empirically requires pure items
anchoring each dimension, at least one cross-loaded item, and examinees with
uneven skill profiles (``|\theta_{p1} - \theta_{p2}|`` large). In controlled
two-dimensional checks (`720` ratings, four pure items plus two cross-loaded
items), `:softmin` with estimated ``\kappa \sim \operatorname{LogNormal}(0, 1)``
cleanly separated from additive compensation at moderate correlation
(``\rho = 0.35``, ``\Delta\mathrm{ELPD} = +26.1 \pm 5.6``, avoiding
`+0.38` to `+0.43` logit upward difficulty bias on cross-loaded items) and shrank
``\kappa`` toward zero under compensatory truth, whereas at high trait correlation
(``\rho = 0.80``) scarce uneven profiles left the two models statistically
indistinguishable (``\Delta\mathrm{ELPD} = +0.05 \pm 1.28``). Shared
passage comprehension effects ([person-by-testlet dependence](person-testlet.md))
can also induce correlated low scores across items and require repeated tasks to
separate from item-level bottlenecks.

In a paired simulation, 90 people each received scores from three of six
raters on four single-skill items and two items requiring both skills. The
skill correlation was 0.35. For each item requiring both skills, the
models predicted the expected 0–4 score from a fourth rater who had scored
other people. When the weaker skill limited scoring (true κ = 2), estimating
κ lowered the mean root mean square error (RMSE) from 0.2482 to 0.2226 points across 50
datasets. When the skills averaged together, estimating κ increased mean
RMSE from 0.2079 to 0.2101. All 250 fits contributed, including three that
exceeded the R-hat threshold. Even with a true κ of 2, its 95% posterior
interval averaged 5.42 units wide. Use this comparison to interpret
prediction under these scoring rules. Inferring the rule of an individual
rubric from its estimated κ remains Experimental.

### Dense 2D reproduction, axis orientation, and external-software boundaries

In [Uto (2021)](https://doi.org/10.1007/s41237-021-00144-w), fixed-input
category probabilities agree to machine precision across Julia, Stan, and ACER
ConQuest. On a 600-rating Table 1 sample with all eight loadings free and
positive, research targets in Julia and Stan sample the Appendix 1 posterior
under fixed identity ability covariance, whereas the public `mfrm_spec` fixed-Q
constructor intentionally rejects dense Q matrices lacking pure items because
unmasked positive loading matrices permit axis permutation and local orthogonal
rotations ``(H a_i, H \theta_p)`` that leave ``u_{pi}`` and
``\mathcal{N}(0, I_D)`` invariant. Always state how axes are anchored
(such as pure reference items per dimension) before reporting dimension-specific
ability or loading RMSE; Uto Section 7.1 used distinguishing generating items
(`1.5` vs. `0.2`) and post-hoc axis reordering across 30 replications. Native
ACER ConQuest `patz` runs on the same 2D design required fixed item loadings
(and, when estimating rater slopes, independent item-by-rater cell intercepts),
so common-posterior claims apply strictly to matched Julia and Stan targets,
while three-way rater slope ratios across specifications remain descriptive.

## Workflow

Specifications continue to use the common domain-language constructor. Design
preview, fitting, and cached fitting then cross the explicit namespace boundary:

```julia
spec = mfrm_spec(data;
    family = :mgmfrm,
    dimensions = 2,
    thresholds = :partial_credit,
    discrimination = :none,
    q_matrix = Bool[1 0; 0 1],
)

design = BayesianMGMFRM.Models.preview(spec)

fit_result = BayesianMGMFRM.Models.fit(spec;
    backend = :advancedhmc,
    ndraws = 500,
    warmup = 500,
    chains = 4,
    seed = 20260722,
)
```

The guarded fit accepts a typed sensitivity prior. Its scales are standard
deviations of independent zero-centered normal priors on the raw unconstrained
coordinates; they are not priors on the transformed direct parameters:

```julia
unit_raw_prior = BayesianMGMFRM.Models.GeneralizedPrior(;
    person_sd = 1.0,
    rater_sd = 1.0,
    item_sd = 1.0,
    log_discrimination_sd = 1.0,
    log_consistency_sd = 1.0,
    step_sd = 1.0,
)

prior_check = BayesianMGMFRM.Models.prior_predictive_check(spec;
    prior = unit_raw_prior,
    ndraws = 500,
    rng = Random.MersenneTwister(20260813),
)

sensitivity_fit = BayesianMGMFRM.Models.fit(spec;
    prior = unit_raw_prior,
    backend = :advancedhmc,
    ndraws = 500,
    warmup = 500,
    chains = 4,
    seed = 20260814,
)
```

The same resolved scale values enter fit-cache keys. This
`GeneralizedPrior` route does not accept arbitrary direct-scale priors; those
would require an explicit transform and change-of-variables policy. The separate
normalized/profile priors retain their own documented measure. The prior-predictive result
contains raw and constrained direct parameter draws, replicated scores, and
implication diagnostics. Use it before fitting. For posterior sensitivity,
[check which reweighting or saved-fit comparison route applies](prior-sensitivity.md).
A reweighting result with unreliable weights does not replace a qualified alternative fit.

For independent MGMFRM, the ability-scale row in `diagnostics` and `fit_report` records
the actual `person_sd` in `row.prior.sd`; `fit_artifact` also exposes it as
`ability_prior.sd`. SD 1 retains the `:standard_normal_by_dimension` label;
other scales use `:normal_by_dimension`. These describe independent
`Normal(0, person_sd)` priors conditional on fixed hyperparameters, not
posterior uncertainty or proof of identification. Fixed identity correlation
does not imply unit covariance when `person_sd != 1`. Fit artifacts and report
Q sections mark their embedded design/source-reference prior and gauge metadata
with `design_prior_scope = :source_reference_not_resolved_fit_prior`.
The design manifest itself is unchanged, preserving existing fit-cache keys.
Pointwise/scale checks without a prior report the scale as missing.

For these generalized fits, the posterior density is defined with respect to
the free raw coordinates. Exponentiating a sampled log-loading or
log-consistency, or reconstructing a constrained coordinate, adds no Jacobian
term to that target. Both Julia and the package's Stan models use this
convention; Stan samples an unconstrained `beta` vector. The fit's
`log_posterior` therefore remains a raw-coordinate density even when you inspect
`direct_draws`. Summaries and plots of transformed draws need no density
adjustment. Expressing a density in different coordinates does: for a free
positive coordinate `a = exp(z)`, `log p_a(a) = log p_z(log(a)) - log(a)`.
This distinction follows the
[Stan change-of-variables rule](https://mc-stan.org/docs/stan-users-guide/reparameterization.html#changes-of-variables).

With CairoMakie, generalized fits support posterior intervals,
chain diagnostics and conditional predictive plots for the original rating rows.
See the [plotting guide](fitting.md#Posterior-interval-figures) for coordinate
scales, dimension labels, editing and PDF/SVG export. `BayesianMGMFRM.plot_wright`
supports stable MFRM only and rejects generalized fits.

Equal raw scales do not imply exchangeable constrained priors. For MGMFRM,
the last sorted rater severity is the negative sum of the other `R - 1`
coordinates. With raw variance `s²`, its variance is `(R - 1)s²`, whereas each
free severity has variance `s²`. The same asymmetry holds for log-consistency;
the final reconstructed item step also has a different induced variance when
there are more than three categories. Consequently, renaming raters so that a
different rater occupies the reconstructed position can change the posterior
target even when ratings and matched likelihoods are unchanged. This matters
especially when the data weakly constrain a rater; it is not a data-exclusion
rule or evidence that a particular rater is unreliable.

Setting every raw scale to one is a sensitivity setting, not replication of
the complete prior in [Uto (2021), Appendix 1](https://doi.org/10.1007/s41237-021-00144-w).
For example, that code applies the severity normal density to the full
constrained rater vector, including its reconstructed coordinate; the default
raw-prior path applies it only to the free coordinates. Matching the response equation
or the two package backends therefore does not establish source-posterior
equivalence. The explicit normalized source and exchangeable MGMFRM routes
below are separate targets. `Models.ExchangeablePrior` above remains
fixed-coefficient MFRM-only. Choosing scientific scales and replacing the raw
default remain separate decisions.

### MGMFRM prior choice and comparable scales

The current raw prior, normalized exchangeable reference and normalized source
reference are distinct probability distributions, even with equal numerical
scale settings:

| Prior | Rater/step structure | Role |
| --- | --- | --- |
| Raw `GeneralizedPrior` | Independent free normals, with the last coordinate reconstructed | Public MGMFRM workflow and the existing computational reference; retain IDs and the declared prior. |
| Normalized exchangeable reference | Symmetric zero-sum severity, log-consistency and item-step blocks | Explicit `NormalizedMGMFRMPrior(prior_model=:exchangeable, ...)`; candidate when rater IDs carry no prior scientific distinction. |
| Normalized source reference | Same severity/step blocks; log-consistency additionally distinguishes an explicit rater | Explicit `NormalizedMGMFRMPrior(prior_model=:source, source_rater=..., ...)`; comparison against a declared source target. |

Use `Models.NormalizedMGMFRMPrior` to carry one explicit prior through
prediction, fitting, manual caches and reports. Specify all six scales and the
prior family; the constructor does not select scientific widths. This applies
to fixed-Q MGMFRM with estimated loadings and identity latent correlation.
The fixed-coefficient `ExchangeablePrior` keeps its separate MFRM meaning.
The [normalized-prior walkthrough](examples.md#Explicit-normalized-prior-MGMFRM-workflow)
provides a self-contained fit → diagnostics → save/reload → report script, with
optional figures. Its illustrative scales and short sampling budget are not
scientific recommendations; diagnostic warnings remain visible.

For the source reference, supply `prior_model=:source` and `source_rater` equal
to a rater ID in the data. That ID changes the log-consistency prior mean.
Reports preserve the distribution, kernel/marginal/contrast scales, source
identity and model scope. With CairoMakie loaded, optional bundle figures
`posterior`, `diagnostics`, `predictive`, `prior` and `prior_predictive` use
these same saved draws and prior; prior figures require `include_prior_predictive=true`.

Both Julia/AdvancedHMC and CmdStan use the existing normalized targets. CmdStan
retains its K≥3 boundary and requires `sampling_coordinates = :raw`. AdvancedHMC
also accepts `:orthogonal_person_mean_item_offset`, as used in the walkthrough;
the default remains `:raw`.
The complete normalized prior and likelihood are preserved. Initial values and
jitter use raw coordinates, as do stored samples and parameter diagnostics.
Inspect `fit_metadata(restored).sampler_controls.sampling_coordinates` for the
explicit transformed route; raw records may omit this field.
Correlated MGMFRM and automatic request caching are not connected for this prior. Existing private
v1/v2 sample records keep their formats and identities; the public result and
manual fit cache have separate types/schemas. Existing raw fits keep their
meaning. Numerical and workflow checks cover only the designs reported here.

For a symmetric zero-sum block of length n, kernel SD `tau` gives marginal
SD `tau*sqrt((n-1)/n)` and pairwise contrast SD `sqrt(2)*tau`. The raw free SD
`sigma` instead gives marginal SD `sigma` for free entries and
`sigma*sqrt(n-1)` for the last entry. Contrast variances are `2sigma^2` between
free entries and `(n+2)sigma^2` when the last entry is involved.

Choosing `tau=sqrt(2)*sigma` matches the raw prior's **average** marginal
variance and average pairwise contrast variance. For n>2 it does not match all
individual distributions or covariances. Using the same numerical scale matches
the free-to-free contrast variance, where such a pair exists, while changing
the other contrasts. State what is held equal before attributing posterior
changes to symmetry alone. Here n=R for rater blocks and n=K-1 for item steps.

For the source reference, write `ell=log(gamma)` and let q denote the explicitly
distinguished rater. Its mean is `tau^2*(1/R-e_q)`, with covariance
`tau^2*(I-11'/R)`. Thus `ell_q-ell_j` has mean `-tau^2` for j≠q, whereas the
exchangeable reference has mean zero. The source rater is not fixed at
consistency one. A relabeling must carry that rater's identity along with the
observations; choosing a different distinguished rater changes the prior.

When no rater has a scientifically distinguished prior role, exchangeability
is the preferred structure for a future scientific candidate. It does not
determine the SDs or establish calibration. For an exchangeable prior, a
declared 95% range `[-delta,delta]` for one severity difference gives
`tau=delta/(sqrt(2)*z_0.975)`. A range `[1/C,C]` for one consistency ratio gives
`tau=log(C)/(sqrt(2)*z_0.975)`. These specify individual prior contrasts, not a
simultaneous guarantee or a recommended practical tolerance. Use prior
predictions to inspect the resulting rating distributions before fitting.

The [free-coordinate density derivation](model-equations.md#Density-on-free-and-constrained-coordinates)
gives the normalizing factor and explains why reconstructing the final effect
does not call for an additional density adjustment. Both the raw and normalized
priors are proper; matching their numerical SD settings does not match their laws.

Inspect category probabilities as well as expected scores. With four categories,
zero location and consistency one, steps `(-1,0,1)` and `(1,0,-1)` both give
expected score 2.5, but their total endpoint probabilities are approximately
0.1545 and 0.8455. Smaller step variance need not reduce endpoint mass when
other facets vary. Concentration in one category, total endpoint probability
and entropy answer different questions; none alone is a prior acceptance rule.

Score direction also matters. Negating abilities, item locations and severities,
and replacing each step vector by its negative reverse, reverses category
probabilities while preserving positive loadings and consistencies. The centered
normalized step prior preserves this transformation. For K>=4 the raw free-step
prior generally does not: `(1,1,-2)` and its reflected `(2,-1,-1)` have equal
full squared norms but different free-coordinate normal densities. Consequently,
the raw prior can give different prior-predictive probabilities to the two middle
categories. When neutrality to score direction is intended, state that requirement
alongside rater exchangeability. This is a score relabeling, not an additional
fixed-label likelihood equivalence or a silent change to `GeneralizedPrior`.

Ability units need the same care. Scaling abilities by t without changing the
response model requires dividing loadings by t and transforming their priors
together. A zero-mean log-loading prior then has mean `-log(t)` in the new
coordinates. `GeneralizedPrior` exposes SDs, with log-loading means fixed at
zero, so changing only `person_sd` is a prior-sensitivity change, not merely a
unit conversion. See [Estimands, origins and units](@ref "Estimands, origins and units").

The normalized Julia reference density also handles binary responses, where
there is no free step density. The current MGMFRM CmdStan model requires at
least three categories; algebra for K=2 does not extend that backend's fitting
boundary.

### MGMFRM sampler defaults and backends

If sampler counts are omitted, both guarded families currently use 100 warm-up
iterations and retain 100 draws per chain across two chains. Thus warm-up is
50% of the 200 iterations per chain and is discarded before the returned draw
matrix is constructed. This is a computational default, not analysis guidance.
The explicit 500 warm-up plus 500 retained draws in the example is also only an
example; choose and report a larger budget when diagnostics or the inferential
target require it. The stable MFRM `fit` entry point has a separate default of
1,000 warm-up plus 1,000 retained draws per chain.

The unwrapped scalar GMFRM and independent MGMFRM routes accept either
`backend = :advancedhmc` or `backend = :cmdstan`. This does not extend to the
Julia-only slope/mean-profile wrappers above. Each CmdStan route uses a package-owned Stan model,
samples the same raw-coordinate prior, applies the Julia identification
transform, and checks Stan's generated pointwise log likelihood against Julia
at every retained draw. An unwrapped MGMFRM specification retains fixed Q and
identity correlation; the explicit correlated workflow below has a separate result type.
`cached_fit` remains AdvancedHMC-only for unwrapped specifications
with `GeneralizedPrior`; normalized priors and slope/mean-profile wrappers
require manual `save_fit_cache`/`load_fit_cache`.
CmdStan is an optional external runtime; inspect it with
`cmdstan_backend_check()` before requesting that backend.

The older `fit(spec; experimental = true)` form remains available during the
migration, but new code should not depend on it. Passing `experimental` inside
the namespace is rejected because the namespace itself is the opt-in.

## Sampling coordinates for independent MGMFRM

To separate common ability/item location movement during sampling, an unwrapped
fixed-Q MGMFRM can use orthogonal person coordinates and loading-weighted item
offsets with AdvancedHMC:

```julia
coordinates = :orthogonal_person_mean_item_offset
controls = (; chains = 4, warmup = 1000, ndraws = 1000, seed = 42, step_size = 0.03)
fit_result = BayesianMGMFRM.Models.fit(spec;
    sampling_coordinates = coordinates, controls...)
check = diagnostics(fit_result; include_location = true)
check.summary
```

The person coordinates include an estimated finite-panel mean in each dimension
and orthogonal contrasts. The item coordinate subtracts the loading-weighted
person mean from difficulty. The transform has unit absolute Jacobian, and the
sampler evaluates the complete original joint prior and likelihood after mapping
back to raw coordinates. It does not fix the person mean to zero or introduce
independent priors on the item offsets. Positive loadings use the active cells
of the admitted fixed Q, including within-item and mixed structures.

`init` and `init_jitter` keep their raw-coordinate meanings. Returned `draws`,
summaries, prediction and parameter diagnostics retain their existing parameter
names and scales. The selected coordinates are recorded in
`fit_result.sampler_controls.sampling_coordinates` for `GeneralizedPrior`, or
`fit_metadata(fit_result).sampler_controls.sampling_coordinates` for
`NormalizedMGMFRMPrior`; manual save/reload preserves
that record. Inspect the full parameter and sampler diagnostics: a different
coordinate choice does not guarantee better mixing or establish model adequacy.

With the default raw `GeneralizedPrior`, automatic caching accepts the same option
(`NormalizedMGMFRMPrior` uses manual save/reload only):

```julia
cached_result = BayesianMGMFRM.Models.cached_fit(spec;
    cache_path = "mgmfrm-location.jls",
    sampling_coordinates = coordinates, controls...)
```

Use the same explicit sampler controls when matching a direct fit to a cache
request. Different coordinate choices have different computation/cache keys,
while the model, prior and stored parameter spaces retain their identities.
Requesting `:raw` from a file created with the alternative coordinates, or the
reverse, raises a cache-key mismatch; choose a separate path or explicitly use
`refresh = true` to replace it. Repeating the same request reloads the saved fit.

The default `sampling_coordinates = :raw` preserves existing behavior and cache
keys, including when explicitly supplied. The alternative is available only for
independent fixed-Q MGMFRM with `backend = :advancedhmc`. CmdStan, correlated
specifications and other model families do not support this coordinate option.

## Location diagnostics for fixed-Q MGMFRM

For an independent fixed-Q `MGMFRMFit`, inspect finite-panel locations when item
difficulties or abilities mix slowly:

```julia
check = diagnostics(fit_result; include_location = true)
check.location_rows
check.location_summary
check.summary # original parameter/sampler assessment, including all warnings
```

At each retained draw, these rows calculate the equally weighted ability mean
over the fitted persons in each dimension. For each item they report its
difficulty, the loading-weighted ability mean `sum(a[i,d] * mean(theta[:,d]))`
over its active Q cells, and difficulty minus that weighted mean. The quantities
precede multiplication by the response-scale constant and rater consistency.
Using the actual draw-specific loadings matters: simply subtracting an
unweighted ability mean does not cancel a location shift in MGMFRM.

Adding a vector `c` to every person's abilities and adding `sum(a[i,d] * c[d])`
to each item difficulty preserves response probabilities. The derived difference
also stays unchanged, for between-item and within-item Q structures. The declared
priors still distinguish those shifted parameter vectors. Consequently, the
additional R-hat and ESS rows can reveal slow movement in a common location;
they do not impose centering, establish likelihood identification, or change the
original diagnostic decision. These means describe the fitted panel, not extra
population-mean parameters. Good diagnostics for a derived difference do not
clear a warning on the full fit.

The calculation uses the saved diagnostic thresholds, validates the stored
chain order and reconstructs model coordinates from raw draws. It works after
`load_fit_cache` and is available in both `view = :full` and `view = :public`.
The default `include_location = false` preserves existing diagnostic and report
output. This option currently applies to `MGMFRMFit`; the separate correlated
MGMFRM result type has not acquired this option.

## Correlated MGMFRM: explicit fitting and saved results

Use this model when the two named ability dimensions should have an estimated
population correlation while item loadings and rater consistency are also
estimated. The Q pattern must be fixed and between-item, with at least two pure
items per dimension and observations on both dimensions for every person.
Within-item Q, additional dimensions, anchors and fitted bias terms are unavailable.
The [runnable example](https://github.com/Ryuya-dot-com/BayesianMGMFRM.jl/blob/main/examples/correlated_mgmfrm.jl)
constructs its own small rating panel and checks save/reload. Its `--cmdstan`
option selects the corresponding backend.

```julia
model = BayesianMGMFRM.Models.correlated(spec; lkj_eta = 2)
prior = BayesianMGMFRM.Models.GeneralizedPrior(
    person_sd = 0.7, rater_sd = 0.4, item_sd = 0.6,
    log_discrimination_sd = 0.3, log_consistency_sd = 0.2, step_sd = 0.5,
)
result = BayesianMGMFRM.Models.fit(model;
    prior, backend = :advancedhmc, ndraws = 100, warmup = 100, chains = 2, seed = 92141,
)
fit_metadata(result)
diagnostics(result)
sampler_diagnostics(result; phase = :warmup)
BayesianMGMFRM.direct_posterior_summary(result) # includes rho
posterior_mcse(result)                         # rho MCSE from transformed draws
posterior_summary(result)                      # raw coordinates, including Fisher z
save_fit_cache("correlated-mgmfrm-fit.jls", result)
restored = load_fit_cache("correlated-mgmfrm-fit.jls")
posterior_mcse(restored)
```

Here `spec` must be an admitted two-dimensional `family = :mgmfrm` specification;
the original remains an independent model. The scales and small sampler budget
above illustrate the API, not analysis recommendations. Inspect
`Models.surface_contract(model)` for the exact operation boundary.
An explicit `GeneralizedPrior` is required for both prior prediction and fitting
this combined model.

Julia fitting defaults to `ad_backend=:auto`, selecting an exact analytic
gradient for the admitted correlated 2D pure-Q target. This includes positive
loadings, product-one rater consistency, reconstructed severity/step constraints,
the correlated ability prior and the LKJ/tanh Jacobian. Inspect
`Models.surface_contract(model).gradient_selection` before fitting and
`fit_metadata(result).sampler_controls.ad_backend` for the actual choice.
Explicit `:ForwardDiff`, `:ReverseDiff` and `:analytic` requests are honored;
a numerical error does not cause a silent switch. This changes computation,
not the likelihood, prior measure, target identity or cache schema. CmdStan
continues to use its own automatic differentiation. This route does not add
JointRatings recording effects, criterion-specific rater effects or paired-event
dependence, and its optimization does not establish empirical model adequacy.

For pure item i, the adjacent-category logit is
`1.7 * gamma_r * (a_i,d(i) * theta_p,d(i) - b_i - r_r - s_i,h)`.
Active loadings are positive, rater consistencies have product one, severities
sum to zero, and nonbaseline steps sum to zero. Ability pairs are jointly normal
conditional on rho with covariance `person_sd^2 * [1 rho; rho 1]`; other free raw
coordinates retain the selected normal priors. LKJ eta is a fixed integer shape
from 1 to 10,000, not a standard deviation. Its prior is declared on rho and
`rho = tanh(z)` contributes its Jacobian exactly once. A supplied `init` vector
ends in Fisher z. Priors anchor locations/scales that the conditional likelihood
alone does not identify; successful sampling does not resolve that distinction.

Julia and `backend = :cmdstan` return `Models.CorrelatedMGMFRMFit`.
Raw/direct summaries, MCSE, diagnostics, metadata, full `fit_artifact` and manual
fit caches preserve the prior and z/rho meanings. `diagnostics` retains the fitted
thresholds; MCSE applies no precision acceptance margin. The dedicated fit cache
validates the sample, artifact and target even with `verify_hash = false`.
Existing independent `MGMFRMFit` objects and caches retain their interpretation.
Use trusted caches within a compatible Julia environment.

Reports, exported tables and optional CairoMakie figures are available;
automatic request caching remains unavailable for this result type.
Its numerical and short-run engineering checks do not establish convergence,
posterior agreement, recovery or a scientifically accepted prior/domain.

### Prior and conditional posterior prediction

Use the same explicit prior to examine implied ratings before fitting:

```julia
using Random
before = BayesianMGMFRM.Models.prior_predictive_check(model;
    prior, ndraws = 1000, rng = MersenneTwister(41))
predictive_check_summary(before; include_grouped = true)

after = posterior_predictive_check(result; rng = MersenneTwister(42))
predictive_check_summary(after; include_grouped = true)
probabilities = predictive_probabilities(result; draw_indices = [1, 4, 1])
scores = posterior_predict(result; draw_indices = [1, 4, 1], rng = MersenneTwister(43))
```

The prior check samples `(rho + 1)/2` from `Beta(eta, eta)` and abilities from
their joint normal prior. Its raw draws end in Fisher z, while its direct draws
end in rho. Log-loadings and free log-consistencies follow the selected normal
priors before transformation. Observed ratings provide the comparison, without
updating the simulated prior. The existing `plot_predictive(before)` can display
the generated category-proportion comparison when CairoMakie is loaded.

Posterior prediction conditions on each joint draw of the existing abilities,
loadings, difficulties, severities, consistencies and steps. Population rho
affects their posterior distribution; applying it to sampled abilities again
would change the model. Category probabilities retain the literal 1.7 factor.
Their array is draws by observations by categories in the saved category order;
score matrices use the original integer labels. With no selection all retained
draws are used. `ndraws` selects with replacement; `draw_indices` preserves order
and duplicates. Supply only one of those controls. A local seeded RNG reproduces
selection and simulation after `load_fit_cache` in the same Julia environment.

Both checks concern the existing rating rows and facet levels. Posterior checks
return the selected indices, prior/model identity and sampling-quality flag;
sampling warnings remain relevant even when observed and replicated summaries
agree. These checks describe same-data implications, not held-out accuracy,
parameter recovery or prediction for new persons, items or raters. Those targets
require separately specified validation and, for new levels, integration over
their unknown effects.

### Reports and figures from saved results

The report starts from the saved model and prior, retains sampling warnings,
and separates raw coordinates from model-coordinate summaries. It labels
ability/loading dimensions, reports rho intervals and MCSE prominently, and
includes the reconstructed last-rater and item-step constraints. Q specifies
structural zeros; an active Q entry is an estimated positive loading, not a
coefficient fixed at one. Prior SDs and LKJ eta are fixed inputs; the last-rater
and last-step priors are induced by the sum constraints. The report explains
their rater-label dependence and the role of priors in setting location/scale.

```julia
report = fit_report(restored; include_prior_predictive = true,
    prior_predictive_ndraws = 100, seed = 42, require_complete = true)
println(fit_report_markdown(report))
save_fit_report_bundle("correlated-report", restored;
    include_prior_predictive = true, prior_predictive_ndraws = 100,
    seed = 42, require_complete = true)
reopened = load_fit_report_bundle("correlated-report"; require_complete = true)
```

Reports default to `view = :public`; `view = :full` retains reproduction details.
Markdown previews selected rows, while JSON and table exports retain all rows.
MCSE describes simulation precision and is distinct from credible intervals.
Report completeness means no captured section errors; it does not mean that
MCMC diagnostics passed or that every analysis is implemented. Unsupported
analyses state their reasons. Optional prior checks use the saved prior without
changing the posterior comparison. Failed requested sections remain visible;
`require_complete = true` prevents exporting them as a complete report.

```julia
using CairoMakie
BayesianMGMFRM.plot_posterior(restored; block = :person, dimension = "communication")
BayesianMGMFRM.plot_posterior(restored; block = :latent_correlation)
BayesianMGMFRM.plot_diagnostics(restored; block = :latent_correlation)
BayesianMGMFRM.plot_predictive(restored; seed = 42)

save_fit_report_bundle("correlated-report-with-figures", restored;
    include_prior_predictive = true, prior_predictive_ndraws = 100,
    posterior_lower = 0.1, posterior_upper = 0.9, predictive_interval = 0.8,
    seed = 42, require_complete = true,
    figures = (posterior = (block = :item_dimension_discrimination, dimension = "communication"),
        diagnostics = (block = :latent_correlation,), predictive = NamedTuple(),
        prior = (block = :latent_correlation,), prior_predictive = NamedTuple()))
```

Use the dimension labels in the fitted specification; `communication` belongs
to the runnable example. Posterior/diagnostic figures default to model
coordinates; `scale = :raw` shows Fisher z and the raw log coordinates instead.
All retained draws enter parameter summaries and diagnostics. Only prediction
uses optional `ndraws` or `draw_indices`. Figure bundles take their intervals,
selection and seed from the report call and export PDF, SVG and numerical JSON.
Prior figures use the report's already generated prior summaries. Reconstructed
steps lacking stored convergence rows are labelled unavailable in trace/rank
figures; fixed baselines are distinguished from estimated precision. No finite-panel
location diagnostic view or Wright map is provided for this model.

## Two-dimensional correlation density

The namespace also provides a density for an exactly
two-dimensional simple-structure Q design with at least two
pure items per dimension and observations on both dimensions for every person.
It appends one raw coordinate `zρ` to the existing parameter vector and sets
`ρ = tanh(zρ)`. Person abilities receive a bivariate normal prior with fixed
marginal scale and correlation `ρ`; `ρ` receives a normalized two-dimensional
LKJ prior including the `tanh` Jacobian. Existing response likelihood terms and
all earlier raw coordinates remain unchanged.

```julia
correlation_spec = mfrm_spec(data;
    family = :mgmfrm,
    dimensions = 2,
    thresholds = :partial_credit,
    discrimination = :none,
    q_matrix = Bool[1 0; 0 1; 1 0; 0 1],
)

candidate = BayesianMGMFRM.Models.
    free_latent_correlation_2d_candidate(correlation_spec; lkj_eta = 2)

raw = BayesianMGMFRM.initial_params(candidate; zrho = 0.0)
state = BayesianMGMFRM.Models.
    free_latent_correlation_2d_state(candidate, raw)
diagnostics = BayesianMGMFRM.Models.
    free_latent_correlation_2d_diagnostics(
        correlation_spec,
        raw;
        finite_difference_coords = (1, 2, length(raw)),
    )
```

This exactly two-dimensional implementation accepts positive integer `lkj_eta` values.
Its name deliberately retains `2d`: independently transforming pairwise
correlations would not ensure a positive-definite matrix in higher dimensions,
where an LKJ-Cholesky parameterization is required. This density-only candidate
does not itself accept fitting or cache operations; use the explicitly wrapped
specification above for the separate fitting workflow. Its public diagnostics evaluate
the density and selected gradient coordinates only; they do not assess sampler
convergence or response-level recovery.

## Stability and evidence limits

The `BayesianMGMFRM.Models` interfaces may change in a minor release;
pin the package version when using these interfaces. A successful run demonstrates
only that exact configuration. It does not establish broader source-equation coverage,
identification robustness, known-truth recovery, predictive validity,
sensitivity robustness, external-software agreement, construct validity, or
real-data validation.

Targeted Float64 tests exercise the stable-residual switch and extreme
subnormal inputs, but they do not establish numerical stability for every
dataset or sampler trajectory. At the smallest representable scales, gradient
contributions may round to zero; users should treat this as a documented
numerical limit rather than validation evidence.

Artifact digests support transport and reproducibility checks, but a matching
digest does not by itself establish scientific equivalence, execution
authenticity, or external validation.

## API reference

```@raw html
<a id="BayesianMGMFRM.Models"></a>
<a id="BayesianMGMFRM.Models.GMFRMFit"></a>
<a id="BayesianMGMFRM.Models.MGMFRMFit"></a>
<a id="BayesianMGMFRM.Models.MultidimensionalMFRMFit"></a>
<a id="BayesianMGMFRM.Models.CorrelatedMFRMSpec"></a>
<a id="BayesianMGMFRM.Models.CorrelatedMFRMFit"></a>
<a id="BayesianMGMFRM.Models.CorrelatedMGMFRMSpec"></a>
<a id="BayesianMGMFRM.Models.CorrelatedMGMFRMFit"></a>
<a id="BayesianMGMFRM.Models.ExchangeablePrior"></a>
<a id="BayesianMGMFRM.Models.ExchangeableMFRMFit"></a>
<a id="BayesianMGMFRM.Models.correlated"></a>
<a id="BayesianMGMFRM.Models.GeneralizedPrior"></a>
<a id="BayesianMGMFRM.Models.NormalizedMGMFRMPrior"></a>
<a id="BayesianMGMFRM.Models.NormalizedMGMFRMFit"></a>
<a id="BayesianMGMFRM.Models.surface_contract"></a>
<a id="BayesianMGMFRM.Models.free_latent_correlation_2d_contract"></a>
<a id="BayesianMGMFRM.Models.preview"></a>
<a id="BayesianMGMFRM.Models.prior_predict"></a>
<a id="BayesianMGMFRM.Models.prior_predictive_check"></a>
<a id="BayesianMGMFRM.Models.free_latent_correlation_2d_candidate"></a>
<a id="BayesianMGMFRM.Models.free_latent_correlation_2d_state"></a>
<a id="BayesianMGMFRM.Models.free_latent_correlation_2d_diagnostics"></a>
<a id="BayesianMGMFRM.Models.fit"></a>
<a id="BayesianMGMFRM.Models.fit_cache_key"></a>
<a id="BayesianMGMFRM.Models.cached_fit"></a>
```

The [API reference](api-experimental.md) documents the model types,
priors and callable functions. The model explanations and examples remain above.

## Correlations among three traits

Use the separate [Correlated3D workflow](correlated-3d.md) for its declared three-dimensional pure-Q domain. Its normalized priors and unit marginal scales differ from the existing 2D wrappers; changing a dimension label does not select it.

For repeated performances with changing predictors, see
[between-person and within-person explanation](repeated-performances.md). For
scalar unit-slope person-by-testlet cluster dependence, matched zero-variance
comparators, and new-cluster prediction, see
[Person-by-Testlet Dependence](person-testlet.md).

For explicit scalar criterion-specific coefficients and binary/ordinal supports,
see [Compare Criterion Effects](criterion-effects.md). This retains unit loadings
and conditional independence given the declared shared effects.
