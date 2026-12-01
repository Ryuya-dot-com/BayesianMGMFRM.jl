# Model Equations

!!! note "Development manual"
    Use the [matching source and installation instructions](installation.md).
    This manual covers the development version. Each model guide gives its design requirements and interpretation limits.

This is a reference for readers who have seen the
[worked probability example](rating-model-theory.md). Code using `spec` or a fit
assumes that you already constructed that model; it is not a standalone analysis.
An equation being representable does not imply that every combination can be fitted.

For a first explanation with a worked three-category example, read
[How Rating Models Work](rating-model-theory.md). This page gives the more
detailed mathematical and source conventions.

`BayesianMGMFRM.jl` keeps model-equation metadata separate from fitting
availability. The [`model_equation`](@ref) contract records the intended family,
category kernel, primary-source references, required parameter blocks,
identification restrictions, implementation gaps, and whether a specification is
fit-ready. `fit_ready` describes the stable compiler route;
`experimental_fit_available` separately identifies an executable generalized
configuration.

Fitting supports one-dimensional MFRM/RSM/PCM, fixed-coefficient
multidimensional MFRM, scalar GMFRM with item discrimination × rater consistency,
and fixed-Q confirmatory MGMFRM with `dimensions >= 1`. Fixed-coefficient MFRM
uses independent abilities by default; `Models.correlated(spec)` explicitly
selects population correlation for two between-item dimensions. See
[Correlated ability dimensions](experimental.md#Correlated-ability-dimensions)
for its priors, coordinate transformation and fitting constraints.
The [route-specific conventions](#Fixed-coefficient-routes-and-their-priors)
distinguish scalar MFRM from the fixed-Q routes. For independent/correlated
multidimensional MFRM, [prior scales and facet labels](@ref "Prior scales, facet labels and locations")
explain its reconstructed rater/step distributions and prior-anchored locations.
Broader GMFRM/MGMFRM specifications expose source-aligned manifests and preview
compiler rows for review. Only the restricted generalized configurations in
[Scope and Releases](scope.md) can be fitted.

## Source Map

- Partial-credit lineage: Masters (1982), DOI
  [`10.1007/BF02296272`](https://doi.org/10.1007/BF02296272).
- Rating-scale lineage: Andrich (1978), DOI
  [`10.1007/BF02293814`](https://doi.org/10.1007/BF02293814).
- Generalized MFRM target: Uto and Ueno (2020), DOI
  [`10.1007/s41237-020-00115-7`](https://doi.org/10.1007/s41237-020-00115-7).
- Multidimensional generalized MFRM target: Uto (2021), DOI
  [`10.1007/s41237-021-00144-w`](https://doi.org/10.1007/s41237-021-00144-w).

The [`model_family_contract`](@ref) complements this equation manifest.
Calling it without an argument returns the family skeleton; calling it with a
specification or design returns the exact category kernel, multidimensional
structure, aggregation rule, loading policy, step owner, latent-correlation
policy, identification status, and fitting boundary for that object.

```julia
contract = model_family_contract(spec)
contract.dimensionality.classification
contract.steps.owner
contract.support.implementation_status
```

See [API](api.md) for the rendered [`model_equation`](@ref) and
[`model_family_contract`](@ref) docstrings.

## Fixed-coefficient routes and their priors

With categories indexed ``0,\ldots,K-1``, the scalar unit-logit PCM uses

```math
\log\frac{P(Y_{pir}=k)}{P(Y_{pir}=k-1)}
=\theta_p-b_i-s_r-d_{ik},\qquad k=1,\ldots,K-1.
```

Its K-1 transition offsets sum to zero within each item. RSM instead shares
one such vector across items. In generalized implementation arrays, an extra
leading zero marks the baseline log weight; it is not a second transition.
Thus binary responses have one transition offset, fixed to zero, and no free
step parameter. For K>2 there are K-2 free offsets in each centered vector.

These routes must be distinguished before assigning priors:

| Route | Location and step conventions without user hard anchors | Prior meaning |
| --- | --- | --- |
| Primary `0.2.0-DEV` scalar `mfrm_spec(...; prior = :default)` (`identification = :isometric`) | Item difficulties, rater severities, and shared/item-owned steps sum to zero via orthonormal Helmert bases; person locations centered around estimated `population_mean` ``\mu_\theta`` with estimated SD `residual_sd[person]` ``\sigma_\theta``. | Exact label-permutation-invariant equal marginal prior SD (`1.0` logit) on every constrained facet and step coordinate; ``\mu_\theta \sim \mathcal{N}(0, 2.5)`` and ``\sigma_\theta \sim \mathrm{LogNormal}(0, 0.5)``. |
| Reference-coded scalar `family=:mfrm`, `BayesianMGMFRM.Legacy.MFRMPrior` (`identification = :reference`) | First item and rater levels fixed at zero; person locations free; shared RSM or item-owned PCM steps sum to zero. | Independent zero-centered normals on free coordinates. Fixed reference coordinates have no prior density. The final step is minus the sum of the free steps. |
| Fixed-coefficient multidimensional MFRM, `BayesianMGMFRM.Legacy.MFRMPrior` | Active Q coefficients one; rater severities sum to zero; item and person locations prior-anchored; item-owned PCM steps. | Independent free-coordinate normals, including R-1 free severities. The reconstructed rater and step need not have the same variance as free entries. |
| The preceding route with `Models.ExchangeablePrior` | Same likelihood and constraints. | A normalized exchangeable centered rater prior replaces the free-rater prior. Item, ability and free-step priors retain their previous meanings. |
| D1 `Models.slope_restriction` with both slope types `:fixed_one` and exchangeable `NormalizedMGMFRMPrior`, optionally `MeanProfilePrior` | Rater severities and item-owned steps sum to zero; item and person locations remain free; the raw response equation retains 1.7. | Centered exchangeable normal rater and step residuals; independent person/item normals. Mean profiles add fixed item/step means. This prior is distinct from scalar `BayesianMGMFRM.Legacy.MFRMPrior`. |

### Isometric Helmert 1D MFRM (`prior = :default`) and why over-anchoring biases off-target panels

In `0.2.0-DEV`, the recommended unanchored 1D Bayesian MFRM specification
(`mfrm_spec(table; ..., prior = :default)` or `mfrm_spec(data; identification = :isometric)`)
separates overall cohort location and spread from symmetric zero-sum facet subspaces:

```math
\log\frac{P(Y_{pir}=k)}{P(Y_{pir}=k-1)}
= \mu_\theta + \sigma_\theta z_p - b_i - s_r - d_{ik},
\qquad z_p \sim \mathcal{N}(0, 1),\quad
\mu_\theta \sim \mathcal{N}(0, 2.5),\quad
\sigma_\theta \sim \mathrm{LogNormal}(0, 0.5).
```

For any zero-sum block of ``J \ge 2`` levels with orthonormal Helmert columns ``C_J \in \mathbb{R}^{J \times (J-1)}`` (``C_J^\top C_J = I_{J-1}``, ``\mathbf{1}_{J}^\top C_J = \mathbf{0}``), the mapping
``\mathbf{x} = \tau \sqrt{J/(J-1)}\, C_J \boldsymbol{\eta}`` with ``\boldsymbol{\eta} \sim \mathcal{N}(\mathbf{0}, I_{J-1})`` induces covariance ``\tau^2 \frac{J}{J-1}(I_J - \mathbf{1}_{J}\mathbf{1}_{J}^\top / J)``, so every level has exact marginal prior variance ``\tau^2`` (`1.0` under `prior = :default`) and permuting level labels corresponds to an orthogonal transformation ``Q = C_J^\top P C_J`` that leaves both the prior and likelihood invariant.

By contrast, in an unanchored reference-coded specification (`s_1 = 0`, `b_1 = 0`) paired with a zero-mean fixed-SD person prior ``\theta_p \sim \mathcal{N}(0, \sigma_\theta^2)``, **two competing origin anchors act simultaneously**: ``b_1 + s_1 = 0`` fixes the first item–rater cell at zero while the person prior pulls average ability ``\bar{\theta}`` toward zero. When true cohort ability relative to the rubric is strongly positive (ceiling targeting) or negative (floor targeting), shrinkage of ``\theta_p`` toward zero forces unanchored facet parameters ``b_i`` and ``s_r`` (``i, r > 1``) to absorb the overall cohort offset even though ``b_1 = s_1 = 0`` cannot move, distorting or inverting contrasts such as ``s_2 - s_1``. Estimating ``(\mu_\theta, \sigma_\theta)`` while constraining ``\sum_i b_i = 0`` and ``\sum_r s_r = 0`` eliminates both reference-label prior asymmetry and off-target shrinkage transfer; `identification_declarations(spec)` flags unanchored reference-coded `BayesianMGMFRM.Legacy.FacetSpec` objects with `:over_anchored_reference_prior_risk`.

For the last route, set ``\widetilde\theta=1.7\theta``,
``\widetilde b=1.7b``, ``\widetilde s=1.7s`` and
``\widetilde d=1.7d`` to obtain the unit-logit equation above. Transform the
prior means and SDs at the same time. `MeanProfilePrior(units=:unit_logit)`
converts its supplied means only; the base-prior SDs still use raw units.
This conversion is specific to this fixed-one D1 route, not a rule to multiply
every generalized-model parameter by 1.7.

For this route, ``\theta_p-b_i`` is invariant when all person and item
locations are shifted together. The proper priors determine their separate
positions along that likelihood-invariant direction. With J persons, R raters,
I items and item-owned PCM steps, there are ``J+(R-1)+I+I(K-2)`` free parameters.
The ordinary scalar route instead has ``J+(R-1)+(I-1)+I(K-2)``. An extra free
item location does not make the conditional response family multidimensional.

Hard anchors replace the relevant scalar reference convention; they are fixed
values, not uncertain measurements. Re-expressing samples in a centered gauge
does not replace their original prior with an exchangeable prior. A same-target
software comparison must match the induced joint prior, not just this response
equation or the names of the constraints.

The scalar default reference is the first level in the stored label order, not
the first input row. Inspect `data.rater_levels`, `data.item_levels` and the
display of `spec`. Reordering rows preserves those levels; renaming IDs can
change which physical rater/item is the reference. With `r1=0` and independent
`r2,r3 ~ Normal(0,sigma)`, the prior variances of `r2-r1` and `r2-r3` are
`sigma^2` and `2sigma^2`. This is a particular prior on contrasts, not a neutral
choice for interchangeable raters. Scalar fit reports retain this caveat in
their fixed-coordinate warnings; it is a model-interpretation warning, not a
failed convergence diagnostic. A lone fixed facet, including `rater=nothing`,
does not create free within-facet contrasts.

Changing references preserves the same posterior only when the full probability
model is transported, including abilities, priors and any absolute cut scores.
Simply reusing the SD keywords after relabeling is a new prior specification.
See [Comparing fit and decisions](migration-facets-conquest.md#Comparing-fit-and-decisions)
for analysis selection and the distinction between transformed samples and a refit.

## Generalized Partial-Credit and Multidimensional Structure

The guarded scalar GMFRM implements the **printed Eq. 9** of Uto and Ueno
(2020), with multiplier `alpha_i * alpha_r` and rater-owned steps. The same
article's Appendix (p. 493) multiplies these slopes by **1.7** in both the Stan
sampling statement and the generated pointwise log likelihood. The package
defaults to **1.0** for the 2020 scalar route and also implements the Appendix multiplier. The distinct 2021 multidimensional
Eq. 6 uses 1.7 and item-owned steps, as does its published Stan implementation.
[2020 paper and Appendix](https://doi.org/10.1007/s41237-020-00115-7) ·
[2021 paper](https://doi.org/10.1007/s41237-021-00144-w) ·
[2021 author code](https://github.com/AI-Behaviormetrics/Multidimensional-GMFRM/blob/master/mult_gmfrm_uto.stan)

The 2020 scalar study asked how well a person's ability could be measured when
raters differed in severity, consistency and use of the rating categories.
In its simulations, allowing both rater-specific slopes and category steps
gave the best performance when low consistency and restricted category use
occurred together (Tables 5–6). In the peer-assessment study, the authors
also compared how well ability estimates agreed across subsets of ratings
(Table 10). They identified using the model to select or flag raters as
future work. [Uto and Ueno (2020), Sections 8–10](https://doi.org/10.1007/s41237-020-00115-7)

The family contract records the selected equation in
`category.source_scale_contract` and exposes the following structural fields.

| Family | `logit_scale` | `step_owner` | `loading_scope` | Adjacent-category log odds |
| --- | --- | --- | --- | --- |
| Scalar MFRM (`family = :mfrm`) | `1.0` | `:global` or `:item` | `:unit_slope` | ``\theta_p - \beta_i - \beta_r - d_{ik}`` |
| Scalar GMFRM (`family = :gmfrm`) | Positive finite `L`, default `1.0` | `:rater` (default) or `:global` | `:entire_linear_predictor` | ``L\,\alpha_i \alpha_r (\theta_p - \beta_i - \beta_r - d_{rk})`` |
| Fixed-Q MGMFRM (`family = :mgmfrm`) | `1.7` (`1.0` optional in `ScaleIdentifiedMGMFRMPrior`) | `:item` | `:ability_only` (`rater_consistency_scope = :entire_linear_predictor`) | ``L\,\alpha_r \left(\sum_{d=1}^{D} a_{id}\theta_{pd} - \beta_i - \beta_r - d_{ik}\right)`` |

Direct numerical comparison of discrimination parameters across those families
therefore requires a predeclared scale and structural harmonization rather than
an implicit comparison.

For a `FacetData` object, the two choices are independent. The default
`thresholds=:partial_credit` estimates one centered step vector per rater as
in the 2020 model. The restriction `thresholds=:rating_scale` replaces
`d[r,k]` with a single `d[k]` shared across all raters and items. With five
categories these choices estimate three free steps per rater or three in
total. Both keep separate rater severities and consistency slopes. Choose
`source_logit_scale=1` for printed Eq. 9, `1.7` for its Appendix multiplier,
or a custom positive finite value. The package prior applies once to each
free coordinate. Fit metadata records the multiplier and step owner.

```julia
spec = mfrm_spec(data; family=:gmfrm, discrimination=:rater, source_logit_scale=1.7)
result = fit(spec)  # Julia NUTS; use backend=:cmdstan for CmdStan
BayesianMGMFRM.fit_metadata(result).logit_scale
```

With the matching R wrapper, use `fit_mgmfrm(..., model = "gmfrm", logit_scale = 1.7)`
and omit `slope` for this two-slope specification. Set `steps = "global"` to
share steps or `steps = "rater"` to use the original rater-specific structure.

In a paired CmdStan stress test, 50 panels of 30 people, five items and ten
raters each provided three versions of the same ratings. Using the Appendix
prior on the full model and its shared-step restriction, the following
differences concern repeat ratings for the same people, items and raters.

| Perturbation among ten raters | Repeat-rating KL difference at L=1, rater steps minus shared steps (95% Monte Carlo interval) | At L=1.7 |
| --- | --- | --- |
| Four inconsistent raters | +0.0018 (+0.0008, +0.0028) | +0.0017 |
| Four raters restricting category use | −0.0550 (−0.0589, −0.0511) | −0.0552 |
| Two of each | −0.0250 (−0.0277, −0.0223) | −0.0252 |

Negative differences favor rater-specific steps. Under restricted category
use at L=1, both choices recovered standardized abilities similarly (RMSE
0.1781 with rater-specific steps, 0.1788 with shared steps). On the generating
ability scale, RMSE was 0.2841 and 0.2426, respectively, and 95% coverage was
87.3% and 94.3%. All fits contributed to those averages. Only 46/50 and 12/50,
respectively, met the joint numerical criterion. The predictive difference
kept its direction in the eleven pairs where both fits qualified.

In the mixed condition, using the package default priors and rater steps,
raising L from 1 to 1.7 changed repeat-rating KL from 0.0374 to 0.0375, while
raw ability RMSE rose from 0.2665 to 0.3283 and coverage fell from 90.8% to
82.6%. Across the 800 fits, 458 met every numerical criterion (rank R-hat,
bulk and tail ESS, E-BFMI, divergences and tree depth). There were no retained
divergences or depth hits. The simulations used a unit-slope baseline with
common steps before the score perturbations, and both coefficient settings
used the same numeric priors.

For the 2020 scalar equation, write the multiplier as `L * a_i * c_r`.
At fixed parameter values, the probabilities at `L = 1.7` are proportional to
the unit-scale probabilities raised to the power 1.7. This concentrates mass
on the most probable categories. If the rater slopes are free, replacing `L = 1` by `L = 1.7` and dividing
every `c_r` by 1.7 yields identical conditional category probabilities. To
preserve the Bayesian model, the prior on each log rater slope must also move
by `-log(1.7)`. Using the same numeric priors in the two fits changes the prior
on effective discrimination. This conversion is specific to the free
rater-slope parameterization.

In a paired CmdStan simulation, 200 datasets generated at `L = 1` each had
60 people, four items and six raters. Fitting both coefficients with the same
numeric priors reduced the mean RMSE of the effective rater multiplier
(`L * c_r`) from 0.2324 at `L = 1` to 0.1992 at `L = 1.7`.
Coverage of its 95% interval fell from 196/200 to 185/200 for the lowest
generating slope and rose from 173/200 to 196/200 for the highest.
Expected-score RMSE on held-out person–rater pairings was 0.2894 and
0.2893 points on the 0–4 scale. Whole-fit sampling diagnostics passed in
172/200 and 141/200 datasets, respectively.

Five further scenarios each used 50 independent datasets and four chains per
fit. A three-rater design used generating coefficient 1.7. Two-rater designs
and three-rater designs with wider rater slopes (0.22–2.80) each used both
generating coefficients. With the same numeric priors, fitting at 1.7 reduced
mean effective rater RMSE in every scenario. The change in held-out
expected-score RMSE ranged from −0.0018 to +0.0025 points. With wide slopes
generated at 1.0, the lowest slope's 95% interval covered truth in 47/50
datasets at 1.0 and 35/50 at 1.7. With wide slopes generated at 1.7, only
12/50 and 8/50 fits passed all numerical checks. Inspect diagnostics for
the selected fit before interpreting its intervals.

For a prior sensitivity check on this scalar model, vary
`BayesianMGMFRM.Models.GeneralizedPrior(log_consistency_sd=...)` in the
`prior` argument to `fit(spec)`. This SD controls the
spread of the **log rater slope**. Section 7.1 of the 2020 paper specifies
SD 1.0 for both the log task discrimination and the log rater consistency.
The package defaults to SD 0.50 for both on the free coordinates. The package
sensitivity study below held item log-slope SD at 0.50 throughout.
For an exact Appendix comparison, also specify the measure and constraints.
On p. 493 the Stan program treats the free discriminations as positive
parameters. It applies lognormal density to every item discrimination,
including the first one determined by the product constraint. The normal
densities on item difficulty and category steps also include the reconstructed
values. The package's `GeneralizedPrior` assigns independent normal densities
to the free coordinates and reconstructs the last item. Setting its two log
SDs to 1.0 matches the stated SDs while giving a different joint prior.
At SD 0.30, 0.50 and 0.80, the central 95%
prior intervals for the effective multiplier are approximately
`L × [0.56, 1.80]`, `L × [0.38, 2.66]` and `L × [0.21, 4.80]`. The item log-slope
SD can be set separately with `log_discrimination_sd`.

The 500 fits above clarify which estimates mixed slowly. Of the 183 fits
with a whole-fit warning, 180 had a warning on at least one rater severity.
All item and rater slopes passed the parameter-level R-hat and ESS checks.
Ability and rater severity enter the predictor through their difference,
so their shared location is informed by the priors. Inspect the diagnostics
for the absolute locations and for the particular contrasts you report.
In these fits the severity contrast between the two endpoint raters passed
in all 500. Individual slope intervals still showed prior-sensitive coverage.

For example, when the generating coefficient was 1.0 and true rater slopes
ranged from 0.22 to 2.80, fitting at 1.7 with log rater slope SDs of 0.30,
0.50 and 0.80 covered the lowest slope in 0, 35 and 48 of the same 50
datasets. Its mean signed bias was +0.256, +0.095 and +0.016, respectively.
Coverage of the largest slope was 49, 48 and 48 of 50. When interpreting an
individual slope, compare its posterior interval and its prior range on the
effective scale `L * c_r`. Prediction for held-out ratings answers a
different question.

The earlier `gmfrm_r3` 200-dataset study used a distinct one-dimensional
specification with adjacent log odds `c_r * (theta_p - b_i - s_r - d_ik)`.
It fixed item slopes at one, used item-owned steps and constrained the geometric
mean of the rater slopes to one. This is a unit-scale specialization of the
response structure in the 2021 Eq. 6. Its estimated ability mean and SD and
its constrained log-slope prior are package choices. The study describes
recovery for that specification.

### Read model parameters and effective slopes

For a fitted scalar GMFRM, fixed-Q MGMFRM, normalized-prior MGMFRM (including
the D1 slope restriction), or correlated-2D MGMFRM, choose the quantity explicitly:

```julia
model_parameters = posterior_summary(result; scale=:model)
raw_coordinates = posterior_summary(result; scale=:raw)
slopes = posterior_summary(result; estimand=:adjacent_logit_slope)
slope_precision = posterior_mcse(result; estimand=:adjacent_logit_slope)
```

The no-keyword summary retains its historical raw-coordinate meaning.
`scale=:model` equals the existing qualified `direct_posterior_summary(result)`;
it does not absorb the fixed response multiplier into loadings or consistency.
The direct parameter list retains its existing scope; reconstructed category
steps are also available in model-coordinate report/plot views.

The slope rows describe `L*a_i*c_r` for scalar GMFRM and `1.7*a_id*c_r` for MGMFRM.
They differentiate the **adjacent-category log odds** with respect to one unit
of the named ability, holding other ability components fixed. Each product is
computed within a stored joint draw, so its mean/interval is not a product of
separate marginal means/intervals. These slopes are not reliability coefficients,
standardized effects or cumulative-event log odds. They include structural Q
zeros and explicitly fixed coefficients; a constant estimated trace does not
become a fixed parameter. Rows flag item-rater pairs without direct observations.
For model comparisons, align ability units, constructs and conditioning as well
as the response units. Scale conversion alone does not match joint priors.

To retain these quantities and their endpoint MCSE in the shared report:

```julia
report = fit_report(result; include_effective_slopes=true,
    include_posterior_predictive=false, include_waic=false, include_loo=false)
save_report("model-report.json", report)
restored = load_report("model-report.json")
```

This report option uses all retained draws and no predictive RNG. The derived
section retains the report's whole-fit diagnostics and prior context; available
MCSE does not certify convergence or scientific precision. The raw/model selector
and slope estimand above do not extend the separate Correlated3D record API or
other joint/association models. Their existing report behavior is preserved.

The related constants `1.7` and `1.702` have different contractual roles.
`1.702` is the conventional minimax scaling constant used to approximate a
normal-ogive response curve with a logistic curve; `1.7` is its commonly
rounded form and is the literal value printed in Uto (2021), Eqs. 4 and 6.
The 2021 Eq. 6 likelihood uses the published literal `1.7`. The family contract records `1.702` only as
`normal_ogive_minimax_reference_constant`. Changing the executable constant
would define a new likelihood version and require regenerated reference
results; it is not a numerical-precision correction to the current source
model.

The guarded MGMFRM kernel follows the conditional response form in Uto (2021),
written here with zero-based category index k and an empty sum for k=0:

```math
P(Y_{pir}=k \mid \boldsymbol{\theta}_{p})
\propto
\exp\left\{
\sum_{m=1}^{k} 1.7\,\alpha_r
\left(
\sum_{\ell=1}^{L}\alpha_{i\ell}\theta_{p\ell}
-\beta_i-\beta_r-d_{im}
\right)
\right\}.
```

This accumulates adjacent-category log odds and then applies softmax, giving
a GPCM-form kernel; it does not use cumulative-event odds ``P(Y\geq k)/P(Y<k)``. There is
no integral over ability inside the conditional response probability. The
package samples person abilities as explicit posterior parameters. Integrating
other parameters out of a marginal posterior conceptually, or approximating a
posterior marginal with HMC draws, is a different operation from defining the
response function.

Uto (2021) describes the multidimensional GPCM basis and proposed MGMFRM as
*non-compensatory*. At the same time, the displayed predictor aggregates active
dimensions through the additive weighted sum
`sum_l alpha[i,l] * theta[p,l]`. The package records the source label separately from the algebra. On a
cross-loaded item, an increase in one ability can offset a decrease in another
while preserving the weighted sum and category probabilities; see the
[worked conditional comparison](experimental.md#Dimension-aggregation-and-item-structure).
No alternative conjunctive or product-of-dimension response kernel is fitted.

The present fixed-Q restriction gives these structural cases:

| Q structure | Meaning | Current status |
| --- | --- | --- |
| One Q column, active for every item | Unidimensional restriction of the MGMFRM kernel | Executable with an explicit one-column Q; not the scalar rater-step GMFRM. |
| Two or more Q columns, exactly one active dimension in every item row | Between-item multidimensionality | Executable in the guarded fixed-Q branch when the remaining design checks pass. |
| Multiple active dimensions in at least one item row | Within-item multidimensionality for those items | A fixed confirmatory zero mask with estimated positive active loadings is executable but warning-bearing; it is not exploratory loading selection. |
| Both single-dimension and cross-loaded item rows | Mixed between-/within-item structure | Representable through fixed Q, subject to Q rank, person support, pure-item, and connectivity review. |
| Dense or freely estimated item-dimension structure as in the unrestricted source parameterization | Every `alpha[i,l]` is potentially estimated without a fixed zero mask | Not implemented by the guarded fit. |
| Conjunctive, product, minimum, or another non-additive dimension rule | A separate operationally non-compensatory response function | Not implemented. |

Uto's Eq. 6 assigns an `alpha[i,l]` parameter to each item-dimension pair and
therefore describes an unrestricted, within-item-capable loading surface rather
than a between-item Q design. The guarded package branch deliberately masks
some loadings to zero with a fixed Q. An all-active mask is not automatically a
valid substitute: the current validator also requires distinguishable Q columns
and adequate identification/design support. The guarded branch is therefore a
restricted Uto-equation candidate, not the complete source loading model.

The [`model_family_contract`](@ref) now exposes this taxonomy directly as
`:unidimensional`, `:between_item`, `:within_item`, or `:mixed_between_and_within_item`, while
`q_matrix_validation` continues to record the lower-level Q rank, person
support, pure-item, and connectivity evidence. A missing Q is rejected during
specification construction; an empty-row Q is rejected by validation and is
never classified as a valid multidimensional structure.

Step sharing is not generated once for every facet:

| Family | Category kernel | Step ownership and sharing |
| --- | --- | --- |
| Stable MFRM/RSM | Rating-scale PCM form | One shared step vector across items and raters. |
| Stable MFRM/PCM | Partial-credit form | Item-specific step vectors shared across raters. |
| Guarded scalar GMFRM | Generalized partial-credit form with item discrimination and rater consistency | Rater-specific step vectors shared across items and persons. |
| Guarded fixed-Q MGMFRM | One- or multidimensional generalized partial-credit form with item-dimension discrimination and rater consistency | Item-specific step vectors shared across raters and dimensions. |

Consequently, adding a new facet does not automatically increase the number of
step vectors. Arbitrary facet-specific, nested, crossed, or partially pooled
step structures require a new likelihood, identification rule, prior, and
reporting contract.

## One versus multiple dimensions under the same kernel

A useful comparison asks whether items need distinct ability dimensions while
keeping the response equation and prior conventions aligned. Set
`family=:mgmfrm, dimensions=1, q_matrix=trues(n_items,1)` for the explicit
one-dimensional restriction. It has adjacent-category log odds

```math
\log\frac{P(Y_{pir}=k)}{P(Y_{pir}=k-1)}
=1.7\,\alpha_r(\alpha_i\theta_p-\beta_i-\beta_r-d_{ik}).
```

The scalar `family=:gmfrm` log odds are
`L * alpha_i * alpha_r * (theta_p - beta_i - beta_r - d_rk)`.
At either scalar multiplier, the two models differ in step owner and whether
item discrimination multiplies locations and steps. Comparing those two named
families is possible, but does not isolate dimensionality.

The one-dimensional MGMFRM keeps positive item loadings, zero-sum rater
severities, product-one rater consistencies, item-owned zero-sum nonbaseline
steps and the same prior rules as its multidimensional counterpart. With K
categories each item has K-2 free steps. Ability origin and scale remain
prior-anchored; admitting one dimension is not a new likelihood-identification
constraint. Raw, normalized exchangeable and normalized source priors remain
explicit choices. The correlated wrapper still requires exactly two dimensions.

For a between-item comparison with one active loading per item, the loading
count and each parameter block's prior convention can be kept the same;
only the ability dimension structure and item assignment change. Cross-loaded
models also change the number and roles of loadings, so the example excludes
them. Equal numeric prior settings do not imply equal joint prior predictive
laws: sharing one ability or using independent dimension-specific abilities
changes dependence between item responses. This is not a nested comparison
obtained by fixing a supported correlation parameter to one.

See the [matched-dimension workflow](common_prediction_comparison.md#Matched-dimensionality-comparison)
for common training/held-out splits. The one-dimensional extension is an
implementation restriction of this equation, not a claim that the published
scalar GMFRM has been reproduced, or evidence of calibrated intervals or
reliable dimensionality selection.

## Estimands, origins and units

For fixed-Q MGMFRM, positive loadings specify orientation but do not by
themselves identify ability origins and units in the conditional response
model. Write the predictor as `a_i' theta_p - b_i`, with the prime here denoting
transpose. For arbitrary shifts `c_d` and positive scales `t_d`, the following
simultaneous change preserves every category probability:

```math
\theta^*_{pd}=t_d\theta_{pd}+c_d,\qquad
a^*_{id}=a_{id}/t_d,\qquad
b^{*}_{i}=b_i+\sum_d a_{id}c_d/t_d.
```

Rater severities, consistencies and item steps are unchanged. This preserves
the fixed zeros of Q, including mixed Q. The declared priors generally
distinguish the transformed parameters; the invariance is a likelihood
property, not equality of posterior targets with unchanged prior formulas.
The normal population ability prior fixes a distributional origin and unit;
it does not force the fitted persons' sample mean to zero or variance to one.

For pure-Q items i and j in the same dimension, this has concrete consequences:

| Quantity | Effect of the change | Interpretation |
| --- | --- | --- |
| Ability difference `theta_p - theta_q` | Multiplied by `t_d` | Sign and ordering are invariant; magnitude and nonzero practical-equivalence bounds require an ability unit. |
| Loading ratio `a_i/a_j` | Unchanged | Same-dimension relative sensitivity; cross-dimension ratios have separate units. |
| Item-location difference `b_i-b_j` | Adds `(a_i-a_j)c_d/t_d` | Generally origin-dependent, including its sign. |
| Difference `b_i/a_i-b_j/a_j` | Multiplied by `t_d` | Difference between centers in ability coordinates; sign is invariant but magnitude needs a unit. |
| Item location relative to the panel, `b_i-a_i*mean(theta_d)` | Unchanged | Refers to the same fitted-person panel; changing that panel changes the estimand. |
| Rater severity difference or consistency ratio | Unchanged | Conditional on the specified zero-sum/product-one constraints; this does not remove prior sensitivity or establish rating reliability. |
| Matched category probabilities | Unchanged | Person coordinates and item parameters must move together. |

For example, loadings `(0.8,1.6)` and item locations `(0.2,0.1)` give an
item-location difference of `0.1`. Shifting that ability dimension by one
changes the locations to `(1.0,1.7)`, and the difference to `-0.7`, with exactly
the same probabilities. A difference in b remains a valid estimand under a
declared population origin; it is not automatically an origin-free item
comparison. The existing [location diagnostics](experimental.md#Location-diagnostics-for-fixed-Q-MGMFRM)
already report panel-relative locations, using draw-specific loadings.

For a **complete crossed, pure-Q design**, with finite parameters, at least
one item per dimension and nonconstant person abilities in every dimension,
these location/positive-scale changes exhaust the conditional response
model's ambiguity. To see this, take adjacent log odds divided by 1.7. A
nonzero person difference is proportional to each rater's consistency; product
one fixes all consistencies. Dividing them out, then averaging with the
zero-sum rater and item-step constraints recovers severities, steps and the
person-item predictors. Within each dimension, person differences in these
predictors determine loadings and abilities up to a common positive scale;
their levels leave one origin. This argument uses the entire probability
table, not estimated cell frequencies from a single rating panel.

If all persons have the same ability in a dimension, an individual item's
loading and location can compensate each other, so even loading ratios need
not be identified. The completeness claim does not extend here to sparse or
cross-loaded designs, or to a model with abilities integrated out. Structural
Q checks and invariance of a selected contrast alone do not establish those
broader identifiability results or adequate finite-data precision.

For the first core candidate's proper normal raw prior and a finite set of
valid category observations, posterior existence follows separately: each
likelihood is strictly positive and at most one, so its prior integral is in
`(0,1]`. A normalized posterior therefore exists. This does not establish
numerical representability, MCMC convergence, recovery, calibration, or the
scientific appropriateness of the prior.

The [MGMFRM prior comparison](@ref "MGMFRM prior choice and comparable scales")
distinguishes the raw prior from explicit normalized priors, explains
their rater asymmetry and gives explicit scale-matching conventions.

### [Multiplicative scale identification (`ScaleIdentifiedMGMFRMPrior`)](@id multiplicative-scale-identification)

Under prior-only scale anchoring (`GeneralizedPrior` or `NormalizedMGMFRMPrior`
with fixed unit person SD ``\sigma_{\theta_d} = 1``), the multiplicative
non-identification ``a_{id}\theta_{pd} = (a_{id}/t_d)(t_d\theta_{pd})`` is
resolved solely by shrinking ``\log a_{id}`` toward zero. When every item on
dimension ``d`` has weak true discrimination (for example ``a_{id} \in \{0.35, 0.50\}``),
a narrow log-loading prior forces ``a_{id}`` upward toward `1.0` and absorbs
the discrepancy by shrinking posterior person draws ``\theta_{pd}``, producing
severe interval undercoverage even when HMC diagnostics pass.

`Models.ScaleIdentifiedMGMFRMPrior` (compiled via
`Models.scale_identified_target(spec; ...)`) separates **dimension spread**
``\sigma_{\theta_d}`` (`ability_sd[dim=d]`) from **within-dimension relative
item sensitivity** ``\tilde{a}_{id}`` (`loading[i, dim=d]`):

```math
P(Y_{pir}=k \mid \boldsymbol{\theta}_{p})
\propto
\exp\left\{
\sum_{m=1}^{k} L\, c_r
\left(
\sum_{d=1}^{D} \tilde{a}_{id}\theta_{pd}
- \beta_i - s_r - d_{im}
\right)
\right\},
\qquad
\theta_{pd} = \mu_{\theta_d} + \sigma_{\theta_d} z_{pd},\quad z_{pd} \sim \mathcal{N}(0, 1),
```

with ``L \in \{1.7, 1.0\}`` (`logit_scale`), ``\sum_r s_r = 0``,
``\prod_r c_r = 1`` (or ``c_r \equiv 1`` when `rater_consistency = :fixed_one`),
and ``\sum_{m=1}^{K-1} d_{im} = 0``. Every dimension ``d`` must have at least
one pure item ``i \in \mathcal{I}_{d}^{\mathrm{pure}}`` (loading only on ``d``),
and multiplicative scale is identified by one of two explicit constraints:

- `scale_identification = :geometric_mean_one` (label-permutation-invariant):
  pure-item structural log-loadings sum to zero within each dimension via an
  orthonormal Helmert basis,
  ```math
  \sum_{i \in \mathcal{I}_{d}^{\mathrm{pure}}} \log \tilde{a}_{id} = 0
  \quad\Longleftrightarrow\quad
  \prod_{i \in \mathcal{I}_{d}^{\mathrm{pure}}} \tilde{a}_{id} = 1,
  ```
  giving every pure item in ``\mathcal{I}_{d}^{\mathrm{pure}}`` equal marginal
  log-loading prior SD (`log_loading_sd`) while any cross-loaded active pairs
  have independent ``\log \tilde{a}_{id} \sim \mathcal{N}(0, \sigma_{\log a}^2)``.
- `scale_identification = :anchor_item`: one designated pure reference item
  ``i_0(d) \in \mathcal{I}_{d}^{\mathrm{pure}}`` per dimension fixes
  ``\tilde{a}_{i_0(d),d} = 1`` while remaining active loadings have independent
  ``\log \tilde{a}_{id} \sim \mathcal{N}(0, \sigma_{\log a}^2)``.

Additive location is identified either by `location_identification = :zero_mean_population`
(``\mu_{\theta_d} = 0`` with free ``\beta_i \sim \mathcal{N}(0, \sigma_b^2)``)
or `:centered_items_free_mean` (``\sum_{i \in \mathcal{I}_{d}^{\mathrm{pure}}} \beta_i = 0``
via an orthonormal Helmert basis with estimated ``\mu_{\theta_d} \sim \mathcal{N}(0, \sigma_\mu^2)``).
For direct comparison against unit-variance population parameterizations,
`scale = :model` reconstructs draw-by-draw standardized loadings:

```math
a^{\mathrm{std}}_{id} = \tilde{a}_{id}\,\sigma_{\theta_d},
\qquad \text{so that}\quad
\tilde{a}_{id}(\theta_{pd} - \mu_{\theta_d}) = a^{\mathrm{std}}_{id} z_{pd}.
```

## Density on free and constrained coordinates

An equality constraint reduces dimension. A zero-sum vector has no ordinary
n-dimensional density; the package records a density with respect to its n-1
independent coordinates. To see the distinction, let
``u=(z_1,\ldots,z_{n-1})`` and ``z_n=-\sum_{j<n}u_j`` for n>1.

For independent free-coordinate normals, the raw prior is

```math
p_{\mathrm{raw}}(u)
=(2\pi\sigma^2)^{-(n-1)/2}
\exp\left(-\frac{\sum_{j<n}u_j^2}{2\sigma^2}\right).
```

This is already normalized and proper. It gives the last effect variance
``(n-1)\sigma^2``, compared with ``\sigma^2`` for each free effect.

For the exchangeable centered prior with kernel SD ``\tau``, the full vector
has covariance ``\tau^2(I-\mathbf1\mathbf1^\top/n)``. Its density on the **same
free coordinates** is

```math
p_{\mathrm{centered}}(u)
=\frac{\sqrt n}{(2\pi\tau^2)^{(n-1)/2}}
\exp\left(-\frac{\sum_{j=1}^{n}z_j^2}{2\tau^2}\right).
```

The free-coordinate covariance is
``\tau^2(I_{n-1}-\mathbf1\mathbf1^\top/n)``, whose determinant is
``\tau^{2(n-1)}/n``. This gives the normalization above. Each full effect has
SD ``\tau\sqrt{(n-1)/n}``, and each pairwise difference has SD
``\sqrt2\tau``. The word *normalized* in the API does not mean that the raw
prior was improper. It names this explicitly normalized constrained-vector
law and its specified source variant.

Relative to independent free normals with SD ``\tau``, the log-density
correction is ``\frac12\log n-(\sum_{j<n}u_j)^2/(2\tau^2)``. Multiplying n
ordinary normal densities at the constrained vector without the normalization
does not give the displayed free-coordinate density. Fixed-scale constants
cancel in one posterior's normalization, but matter for density comparisons
and cannot be dropped when they depend on a parameter. If n=1 the sole effect
is fixed at zero and contributes no free-coordinate density.

For a fixed zero-sum mean profile m, apply the centered formula to ``z-m``.
Unequal means remove exchangeability of the full prior, while its residuals
remain exchangeable. Increasing means do not impose ordered sampled steps.

Deterministically reconstructing the last coordinate does not add another
Jacobian to these already-declared free-coordinate densities. A **change of
sampling coordinates** does: if ``v=f(u)`` is invertible, then
``p_v(v)=p_u(f^{-1}(v))\lvert\det Df^{-1}(v)\rvert``. For d free coordinates
all multiplied by a positive constant c, the log-density adjustment is
``-d\log c``. For ``a=\exp(z)``, it is ``-\log a`` when expressing a z-density
as an a-density. Transforming stored draws to compute summaries needs no such
weighting. See [Stan's change-of-variables discussion](https://mc-stan.org/docs/stan-users-guide/reparameterization.html#changes-of-variables).

### The two-dimensional LKJ transformation

For the supported two-dimensional correlation target, let
``B(a,b)=\int_0^1 t^{a-1}(1-t)^{b-1}\,dt``. The normalized LKJ marginal is

```math
p(\rho\mid\eta)=\frac{(1-\rho^2)^{\eta-1}}{B(1/2,\eta)},
\qquad -1<\rho<1.
```

With ``\rho=\tanh z``, the Jacobian contributes one more power of
``1-\rho^2``:

```math
\log p_z(z\mid\eta)
=\eta\log(1-\tanh^2 z)-\log B(1/2,\eta).
```

The ability normal density also depends on rho through its covariance
determinant and quadratic form; it is still required in the joint prior.
This is not a prescription to transform pairwise correlations independently
in dimension three or higher. The [correlation guide](experimental.md#Correlated-ability-dimensions)
states the supported designs and parameter restrictions; general LKJ/Cholesky
formulas do not extend that fitting boundary.

## Independent Known-Truth Ordinal Kernel

The research helper [`simulate_local_dependence`](@ref) does not call the
fitted probability or likelihood implementation. Its optional generating
effects below are not additional effects available through `fit`. For row `i`, category `0` has log weight zero and
the standalone adjacent-category recurrence is

```math
\ell_{i0}=0, \qquad
\ell_{ik}=\ell_{i,k-1}+\eta_i-\delta_{ik}, \qquad
P(Y_i=k)=\frac{\exp(\ell_{ik})}{\sum_h \exp(\ell_{ih})}.
```

The generating location records every additive component separately:

```math
\eta_i = A_{p[i],j[i]}-\beta_{j[i]}-\rho_{r[i]}
       +u_{p[i],t[i]}+h_{r[i],s[i]}-g_{r[i],t[i]}
       -d_{r[i]}z_i,
\qquad
A_{pj}=\sqrt{1-(\lambda q_{j2})^2}\,\theta^{(1)}_{p}
       +\lambda q_{j2}\theta^{(2)}_{p}.
```

Here the optional terms represent person-by-testlet variation, rater-response
halo, rater-by-task severity, an omitted second dimension, and sequence drift.
The omitted-dimension control crosses active and inactive items within every
testlet and uses the square-root weight above so its active-item latent variance
does not increase merely because a second independent ability was added.
Individual simulation scenarios activate only their declared components. The
zero/near-zero/small/moderate/large scales are study-local inputs, not model
defaults or universal practical thresholds. This independent data-generating
equation describes generated data only; it does not calibrate an observed-data
diagnostic or enable clustered effects in the fitted model.

Every generated row is sampled independently after conditioning on the full
recorded truth. This differs from the baseline MFRM assumption: omitting a
shared testlet, halo, or second-dimension component leaves shared latent
variation, whereas rater-by-task and sequence terms misspecify the baseline
mean structure. Generated bundles report these cases separately through
`baseline_mfrm_assumption_status` instead of an unqualified global-local-
independence boolean.
