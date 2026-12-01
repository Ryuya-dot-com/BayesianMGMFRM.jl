# Bayesian Fitting

!!! note "Development manual"
    Use the [matching source and installation instructions](installation.md).
    This manual covers the development version. Each model guide gives its design requirements and interpretation limits.

**Before running code:** prepare `data`, `spec` and an explicit prior through
[data validation](data-validation.md) and [the connected workflow](bayesian-workflow.md#connected-analysis).
Read the calculation route and scalar example first. Parallel chains, detailed
sampler controls and specialized models are optional sections. A call to `fit`
starts estimation; reopening an existing fit does not.

Figure recipes below use a compatible existing `fit`. A saved computed report can
be drawn without new predictions; creating a fresh predictive check generates
new responses even though it does not refit the model.

`BayesianMGMFRM.jl` fits identified MFRM/RSM/PCM designs and exposes the
[documented multidimensional and generalized configurations](scope.md#Current-Support)
with explicit model specifications. Validate data
before sampling; inspect the compiled design when reviewing identification or
model structure. The [minimal example](examples.md#Minimal-MFRM-Workflow) runs
the ordinary fit, diagnostics, figures and save/reload sequence.

## [From a rating model to posterior draws](@id calculation-route)

The **model** defines how person ability, item difficulty, rater effects and
category steps determine rating probabilities. The **prior** describes joint
parameter uncertainty before these ratings. Together they define the posterior:
likelihood times prior, normalized over the admitted parameter space. The
[worked probability calculation](rating-model-theory.md) explains this in a
small example; [Model Equations](model-equations.md) gives the exact family,
threshold-owner, sign, scale and identification conventions.

The **sampler** approximates that posterior using draws. These are different
choices: switching a backend does not intentionally change the model or prior,
and a backend being implemented does not establish reliable estimation for
every model/design combination.

| Step | What happens | What you should inspect |
| --- | --- | --- |
| Build the target | The package maps free coordinates to identified model parameters and evaluates log likelihood and log prior. Required transformation Jacobians belong to the target. | Model specification, constraints, Q order, threshold owner and explicit prior |
| Warm up | HMC/NUTS adapts its numerical settings; these iterations are excluded from retained posterior summaries. Random-walk Metropolis uses a different proposal mechanism. | Warmup events and the chosen sampler settings |
| Retain draws | Chains explore the posterior; NUTS uses gradients to propose moves, while random-walk Metropolis proposes local random moves. Draws within a chain can be dependent. | Divergences/tree-depth warnings where applicable, chain agreement, effective sample size and focal MCSE |
| Summarize | Functions transform joint draws into parameters, category probabilities, intervals or decisions. | The requested estimand and conditioning; posterior uncertainty is different from MCMC approximation error |

For standard table-based isometric 1D MFRM specifications (`mfrm_spec(ratings; ..., prior = :default)`),
`fit(spec; chains = ..., warmup = ..., ndraws = ..., seed = ...)` runs analytic-gradient
Julia NUTS with automatic multi-chain threading (`chain_execution = :auto`). On
`prior = :none` 1D specifications, `fit(spec; method = :mmle)` and
`fit(spec; method = :jmle)` provide deterministic frequentist estimation. On
legacy `FacetData` reference-coded `BayesianMGMFRM.Legacy.FacetSpec` objects retained for `0.1.x`
compatibility, bare `fit(spec)` still defaults to `backend = :julia`
(random-walk Metropolis) unless `backend = :advancedhmc` or `backend = :cmdstan`
is requested explicitly, or unless `mfrm_spec(data; prior = :default)` is used
to compile to the isometric target. Generalized rater/item slope
(`slope = :rater | :item | :both`) and scale-identified multidimensional (`q_matrix = ...`,
accepting matrix or label-keyed item-to-dimension mappings, `correlation = :independent | :lkj`,
`rater_slope_scope = :entire_linear_predictor | :ability_only`, and
`aggregation = :additive | :softmin`) models also compile through `mfrm_spec`
with `prior = :default`, using draw-specific orthogonal location decoupling when
`location_identification = :centered_items_free_mean`. Estimation of the
two-dimensional fixed-Q MGMFRM with a pure Q matrix is supported inside the
regime that `validate_design` checks; `ScaleIdentifiedMGMFRM.support_tier(target)`
reports the tier of other configurations
([support tiers](experimental.md#Support-tiers-for-fixed-Q-MGMFRM)). Evidence for parameter recovery
and interval coverage in these generalized
models is limited to specific rating designs.
Additional models remain under `BayesianMGMFRM.Models` with
their own [model/prior/backend restrictions](experimental.md). See
[Backends and Sampler Controls](#Backends-and-Sampler-Controls) for the actual
settings and diagnostic fields.

Common criteria alone do not link separate rater panels. When the generalized
constructor rejects a disconnected design, its error identifies the observed
subsets and suggests shared-examinee ratings or separate within-subset analyses.
The R entry point preserves the original rater IDs in this error. For connected
designs, inspect `validate_design(spec)` for thin bridges and for links lost when
extreme-scoring persons are excluded from the diagnostic screen; those persons
remain in the Bayesian fit. External `fixed_calibration` is available on the
documented 1D MRCML route, and is not supported by the generalized GMFRM/MGMFRM
route.

The example below demonstrates syntax. Its dataset and draw counts are not a
precision guarantee or a recommended sample size. First inspect the design and
prior predictions; after fitting, inspect warnings and MCSE for the quantities
you will report. Saving draws lets you improve reporting without fitting again.

## Supported MFRM/RSM/PCM Fit

The standard `0.2.x` route builds an orthonormal isometric sum-to-zero MFRM
directly from a rating table (`prior = :default`), estimating overall cohort
location (`population_mean ~ Normal(0, 2.5)`) and person spread
(`residual_sd[person] ~ HalfNormal(1.0)`) so label ordering and off-target floor
or ceiling shifts do not distort facet contrasts:

```julia
using BayesianMGMFRM

ratings = (
    examinee = ["E1", "E1", "E1", "E1", "E2", "E2", "E2", "E2", "E3", "E3", "E3", "E3"],
    rater = ["R1", "R2", "R1", "R2", "R1", "R2", "R1", "R2", "R1", "R2", "R1", "R2"],
    item = ["I1", "I1", "I2", "I2", "I1", "I1", "I2", "I2", "I1", "I1", "I2", "I2"],
    score = [0, 1, 2, 0, 1, 2, 0, 2, 1, 1, 2, 1],
)

spec = mfrm_spec(ratings;
    person = :examinee,
    score = :score,
    facets = (item = :item, rater = :rater),
    steps = :item,
    category_levels = 0:2,
    prior = :default,
)

validation = validate_design(spec)
validation.passed || error(validation)
design_summary(spec).prior_summary

fit_result = fit(spec;
    ndraws = 500,
    warmup = 500,
    chains = 4,
    seed = 20260718,
)
qualify(fit_result)
diagnostics(fit_result; kind = :residual_correlation)
```

For scale-identified scalar GMFRM, Julia table inputs, `FacetData` and the R
wrapper use rater-owned category thresholds with rater slopes or both slopes.
Item slopes alone use item-owned thresholds (criterion-owned for a criterion
facet). Set `steps` explicitly to reproduce another specification. In
particular, earlier Julia table calls that omitted `steps` with rater slopes
used item-owned thresholds; specify `steps = :item` to reproduce them. Earlier
`FacetData` GMFRM calls with item-only slopes used rater thresholds; use
`steps = :rater` to retain that model.

For event-level residual correlations, declare `assessment` when distinct
performances can be rated by the same judge. The report's `unit_binding` shows
whether it used assessment IDs, performance IDs and raters, or a grouping
inferred from the observed facets. Each pair needs at least `min_common_units`
shared units (five by default in Julia and R). Earlier R snapshots used three;
set `min_common_units=3` in Julia to reproduce that support rule. With one eligible
pair, use raw Q3 and its posterior predictive comparison. Mean-adjusted Q3
requires at least two pairs. Check `global_summary.adjusted_q3_status` (in R,
`summary$adjusted_q3_status`) and `n_paired_adjusted_draws`. A draw contributes
to the adjusted comparison only when every eligible pair has a finite correlation
in both the observed and replicated ratings, keeping the reference set fixed.
Observed and replicated summaries retain their own available draws. A constant
replicate can reduce the paired denominator without changing the observed estimate.

Rating-scale (`steps = :global`), partial-credit (`steps = :item`), and
rater-scale (`steps = :rater`) regimes share the same workflow. Declaring
`category_levels` preserves the form's intended threshold count when an endpoint
is absent from the realized sample; inspect `design_summary(spec)` and
`validate_design(spec)` before fitting, and do not reduce the scale merely to
remove an empty category.

!!! note "Legacy `0.1.x` reference-coded `FacetData` compatibility"
    Calling `data = FacetData(ratings; ...)` followed by `mfrm_spec(data)` without
    `prior = :default` constructs the legacy reference-coded `BayesianMGMFRM.Legacy.FacetSpec` (`R1 = 0`,
    `I1 = 0`, fixed zero person origin), which carries an explicit
    `:over_anchored_reference_prior_risk` declaration in
    `identification_declarations` (`using BayesianMGMFRM.Legacy`). Pass
    `mfrm_spec(data; prior = :default)` to compile an existing `FacetData` object
    onto the standard isometric `0.2.x` parameterization.

## Posterior interval figures

Install the optional renderer once with `import Pkg; Pkg.add("CairoMakie")`. It is not
required for fitting, summaries, or saved reports. With the isometric fit above:

```julia
using CairoMakie

parameters = [r.parameter for r in posterior_summary(fit_result).rows
    if startswith(r.parameter, "rater[")]
figure = BayesianMGMFRM.plot(fit_result;
    kind = :posterior,
    parameters,
    interval = 0.95,
)
display(figure)
save("rater-posterior.pdf", figure)
save("rater-posterior.svg", figure)
```

For legacy `BayesianMGMFRM.Legacy.MFRMFit`, `GMFRMFit`, and `MGMFRMFit` objects, `BayesianMGMFRM.plot_posterior(legacy_fit; block = :rater, interval = 0.95)` remains available.
The returned Figure can be edited using CairoMakie. Points are posterior
medians; bars are central credible intervals, not predictive intervals or
Monte Carlo error bars. Fixed identification values are labelled and shown as
diamonds without intervals. External anchor uncertainty is not propagated.
The diagnostic note concerns the whole fit, including parameters outside the
selection; an interval figure does not establish convergence.

For legacy `plot_posterior`, use `block = :person`, `:rater`, `:item`, or `:thresholds` for MFRM, or choose
exact names with `parameters = ["rater[R2]", "rater[R1]"]`. Names must match
your data. Explicit names set the order within each axis. Blocks have separate
axes; model-scale figures include fixed reference values and the derived last
threshold. `scale = :raw` instead shows the coordinates in `posterior_summary`
and does not change that function's defaults. A selection above 60 coordinates
asks you to narrow it or set `max_parameters` explicitly; no rows are silently
dropped. Use `size = (900, 600)` to set the figure dimensions.

Figures can be regenerated from an existing fit cache or portable computed report without rerunning MCMC.
First restore its [recorded environment](api-saved-reporting.md#saved-result-reproduction);
native caches and portable computed reports serve different purposes:

```julia
save_report("analysis-report.json", fit_result)
reloaded_report = load_report("analysis-report.json")
figure = BayesianMGMFRM.plot(reloaded_report; kind = :posterior)
```

The same qualified function accepts the existing generalized fit
types. Their model coordinates use transformed draws; `scale = :raw` is an
explicit computational view. MGMFRM accepts a dimension index or declared
label, for example `dimension = 2`, and keeps dimensions on separate axes.
Plotting does not expand the supported model configurations.
The [guarded examples](examples.md#Saved-Generalized-Fits-and-Figures) demonstrate
model-scale intervals, raw-coordinate diagnostics and named-dimension selection
from saved GMFRM/MGMFRM fits, with either Julia or CmdStan estimation.

## 3D item response surfaces for MGMFRM

For a saved independent fixed-Q `MGMFRMFit` obtained with `GeneralizedPrior`
and at least two dimensions, show the probability of each rating category as
a function of two numbered abilities, for a selected item and rater.
This API does not accept `NormalizedMGMFRMFit`, slope/mean-profile models,
correlated models or fixed-coefficient multidimensional MFRM. Their support
for fitting or posterior interval plots does not imply this surface method
is available. Use the [support table](scope.md#Current-Support) to identify
the saved route before calling it:

```julia
using BayesianMGMFRM, CairoMakie
using BayesianMGMFRM.Legacy

restored = load_fit_cache("mgmfrm-fit.jls")
figure = BayesianMGMFRM.plot_response_surface(restored;
    item = "I1", rater = "R1", dimensions = (1, 2),
    x = range(-2, 2; length = 31), y = range(-2, 2; length = 31),
    interval = 0.9)
display(figure)
save("category-response-surfaces.png", figure)
save("category-response-surfaces.svg", figure)

# A single category, with the same color as in the all-category view.
category_figure = BayesianMGMFRM.plot_response_surface(restored;
    item = "I1", rater = "R1", category = 2, dimensions = (1, 2))
# The expectation on the actual numeric rating scale is a separate quantity.
expected_figure = BayesianMGMFRM.plot_response_surface(restored;
    item = "I1", rater = "R1", category = nothing, dimensions = (1, 2))
```

The default `category = :all` uses a distinct, fixed color and legend entry for
each stored rating value. All probability wireframes share a vertical scale
from 0 to 1; color identifies the category, not probability height. The mapping
uses the full fitted category scale even when displaying only one category,
so changing item or rater within the same fit preserves category colors.
`category = 2` means rating value 2, not the second category by position.
Intermediate-category probabilities can rise and then fall with ability.
For crowded wireframes, select a single category or change the viewing angle.

Axes use θ₁, θ₂, and the actual selected dimension numbers. Stored dimension
names remain available for selection and in the numerical result; they do
not automatically become axis labels. A name such as “Technique” requires a
substantive interpretation justified by the rubric and model. This display
follows the numbered abilities and category-specific response surfaces in
[Uto (2021), Fig. 2](https://doi.org/10.1007/s41237-021-00144-w).
Here the curves are posterior means: the calculation evaluates each joint
posterior draw and then averages the probabilities. It does not substitute
posterior-mean parameters into the model. Curvature arises from the ordinal
response link applied to weighted ability; it does not by itself imply an
interaction between the two abilities.

The companion heatmaps show the width of each category's pointwise central
credible interval on a shared continuous color scale. Their category titles
match the wireframe colors. For `category = nothing`, the surface and its
interval summarize expected rating instead. These intervals describe
uncertainty in a response probability or conditional expectation, not an
individual future rating, a simultaneous band over the grid, or MCSE. The
whole-fit diagnostic warning remains visible. Neither a smooth surface nor
a narrow interval establishes convergence or calibration.

The selected rater's severity and consistency remain part of the calculation.
There is no implicit averaging over raters or a population of persons. If Q
excludes an axis for this item, the surface is flat along that axis. With more
than two dimensions, explicitly fix every remaining ability, for example
`dimensions = (1, 2), fixed_abilities = Dict(3 => 0.0)` for a three-dimensional
fit. Stored dimension names are also accepted as selectors. This produces a
conditional slice, not a marginal surface. The grid is on the fitted ability
scale; the default range −3 to 3 is a display choice and does not establish
that observations support predictions throughout that range.

For numbers without installing a renderer, use the same arguments with
`BayesianMGMFRM.item_response_surface(restored; item = "I1", rater = "R1")`.
The result includes `mean`, `lower`, `upper`, and `interval_width` arrays,
indexed as `[x_index, y_index, category_index]` for `:all`, and as
`[x_index, y_index]` for a single category or expected rating.
`category_levels[category_index]` gives the actual rating value.
All retained draws are used by default. An explicit, unique `draw_indices`
selection is recorded in the result and the figure's draw count; reducing it
changes the numerical approximation. Grid size affects computation time.

Figures are editable CairoMakie Figures. `azimuth` and `elevation` set the
static 3D viewing angle in radians; this entry point does not provide browser
rotation controls. It supports the independent MGMFRM fit type and does not
extend fitting support or automatically add figures to report bundles.

## Titles and notes outside the image

All plotting entry points now put the overall title and explanatory note
**outside the image by default**. Axis labels, units, panel headings and keys
remain in the figure. The default `annotation_io = stdout` prints the text in
the Julia REPL or script output, and each call still returns an editable Figure.
Save both parts for a report:

```julia
open("wright-map-note.txt", "w") do note
    figure = BayesianMGMFRM.plot_wright(fit_result; annotation_io = note)
    save("wright-map.svg", figure)
    save("wright-map.pdf", figure)
end
```

The text contains the title, followed by `Note.` and the complete interpretation
and diagnostic information. Use `annotation_io = IOBuffer()` to collect it in
memory, or `annotation_io = nothing` to select the previous embedded format.
With the default, a single main plotting panel starts at `figure[1, 1]`; do not
reuse an old `figure[2, 1]` edit without checking the layout. The option applies
to posterior, prior, diagnostic, predictive, Wright and response-surface plots,
including the supported fixed-Q and correlated-result adapters. It changes
presentation only, not model support, summaries or the retained draw selection.

[APA figure guidance](https://apastyle.apa.org/style-grammar-guidelines/tables-figures/figures)
places the figure number and title above the image and any necessary note below
it. Place the key inside the image. Add the figure number, title and note in
your document. Check the contrast and legibility of lettering and symbols at
the final display or print size. Separate text
and editable PDF/SVG output are useful building blocks, not an automatic
APA-compliance guarantee. Always keep diagnostic warnings, interval definitions,
conditioning and data provenance with the image. The
[gallery](visualization-gallery.md) demonstrates this layout.

## Chain diagnostic figures

Use the same optional renderer to inspect retained draws without reshaping them:

```julia
parameters = [r.parameter for r in posterior_summary(fit_result).rows
    if startswith(r.parameter, "rater[")]
chains = BayesianMGMFRM.plot(fit_result; kind = :diagnostics, parameters)
display(chains)
save("rater-chains.pdf", chains)
save("rater-chains.svg", chains)
```

Legacy fits use `BayesianMGMFRM.plot_diagnostics(legacy_fit; block = :rater)`.
The legacy renderer described below supplies a trace and a rank histogram for
each selected coordinate. Chain colors and
line styles agree across panels. The trace retains the stored chain and
iteration identities; plotting does not thin, subsample, or refit. The default
`scale = :raw` helps inspect computational coordinates. Use `scale = :model`
for transformed parameters. `block`, `dimension`, and exact `parameters` names
work as in the interval figure. The default limit is 12 selected coordinates;
choose a subset or explicitly increase `max_parameters`.

Ranks are pooled across chains for each coordinate, with average ranks for
ties. Each chain's bin fractions sum to one. The gray line is the pooled
histogram, so ties remain visible instead of being randomly separated. Set
`bins = 10` to change the bin count (capped at total retained draws). Compare
chain distributions alongside the trace and numerical diagnostics; similar
rank histograms alone do not establish convergence. Single-chain, fixed-value,
and constant-draw rank comparisons are explicitly unavailable or inapplicable.
The [bayesplot explanation of trace and rank plots](https://mc-stan.org/bayesplot/reference/MCMC-traces.html)
provides further context for interpreting these views.

Parameter captions use existing rank-normalized R-hat and bulk/tail ESS rows.
Derived constraint coordinates without such rows are labelled unavailable.
The note retains whole-fit warnings and extrema even when only one parameter
is shown, plus per-chain reported divergence counts, maximum-depth hits and
E-BFMI. Missing or incomplete sampler statistics remain unavailable; these
panels do not create missing telemetry. Fits use their recorded
diagnostic settings and the same compatibility checks as `diagnostics`.

Warmup parameter draws are not stored and are excluded from these plots. Use
`sampler_diagnostics(fit_result; phase = :warmup)` for separate adaptation
summaries. A fit reloaded with `load_fit_cache` works with the same plotting
call; the editable Figure and PDF/SVG workflow are unchanged.

## Posterior predictive figures

Check whether the fitted model reproduces overall category use:

```julia
predictive = BayesianMGMFRM.plot(fit_result; kind = :predictive,
    ndraws = 200, seed = 42, interval = 0.90)
display(predictive)
save("category-predictive.pdf", predictive)
save("category-predictive.svg", predictive)
```

For standard MRCML, the panels show category counts and group mean scores,
with observed values beside the replicated distributions. The block above
requests 90% pointwise central predictive intervals; change `interval` to
select another width.

The legacy `BayesianMGMFRM.plot_predictive(legacy_fit; ndraws = 200, seed = 42)`
renderer instead shows category proportions: black diamonds are observed,
blue circles are replicated means, and bars are 90% pointwise intervals by
default. Categories
with no observed ratings remain visible. The replication preserves the original
rating rows and uses posterior draws of their fitted persons, items and raters;
it does not generate new facet levels or refit the model.

An observed proportion outside its bar identifies a discrepancy to investigate.
These bars describe replicated category proportions, rather than parameter
uncertainty or Monte Carlo error. They are pointwise intervals, not a simultaneous
band or an overall model-acceptance rule. Overall category use can conceal
differences between raters or items. Inspect the fit's diagnostics and relevant
facet summaries alongside this check. See the
[Stan guide to posterior predictive checks](https://mc-stan.org/docs/stan-users-guide/posterior-predictive-checks.html)
for the distinction between replicated data and parameter draws.

With no selection option, the figure uses every retained draw once, in stored
order. `ndraws = 200` samples 200 draw indices with replacement from the retained
draws. Alternatively, pass `draw_indices = [1, 4, 10]` for exact ordered indices;
repeated indices generate new responses from the same parameter draw. Supply
only one selection option. The caption distinguishes replicated datasets from
the number of distinct posterior draws used. Generating more replications does
not add posterior draws. For large fits, `ndraws` bounds the number of replicated
datasets held in memory.

Each call uses a local `MersenneTwister` with `seed = 1` by default and leaves the
global RNG unchanged. Reuse the same fit, seed and selection options in the same
Julia/package environment to replay the result. Changing only `interval` or
Figure labels does not change the simulated scores. For matching numerical rows:

```julia
using Random
check = posterior_predictive_check(fit_result; ndraws = 200, rng = MersenneTwister(42))
rows = predictive_check_summary(check; interval = 0.9)
```

The figure displays the category-proportion rows from this summary. The same
plotting call accepts `load_fit_cache("analysis-fit.jls")`; retain the seed and
selection arguments with your analysis code. The returned native Figure can be
edited and saved without simulating again. Whole-fit MCMC warnings remain in its
caption. Stable MFRM and the existing GMFRM/MGMFRM fits retain their
respective support limits; this conditional check does not establish performance
for new persons, items or raters.

## Wright map

For a stable MFRM rating-scale or partial-credit fit, compare persons, raters,
items and category boundaries on one logit scale:

```julia
wright = BayesianMGMFRM.plot_wright(fit_result; interval = 0.95)
display(wright)
save("wright-map.pdf", wright)
save("wright-map.svg", wright)
```

Each panel uses the same linked vertical axis. Higher person ability increases
adjacent-category log odds; higher rater severity or item difficulty decreases
them. The `+` and `-` panel headings identify those effects; plotted severity
and difficulty retain their original signs. The figure uses the fit's identified
coordinates without recentering. Horizontal positions identify levels in their
original order; horizontal spacing has no measurement interpretation.

Circles are posterior medians and bars are central credible intervals. Diamonds
mark fixed references or hard anchors, with no interval; external anchor
uncertainty is not propagated. The whole-fit diagnostic note remains visible.
A visually plausible map does not establish convergence or model adequacy.

The boundary panel shows **item difficulty plus category step**, summed within
each draw before computing intervals. This preserves joint item/step uncertainty.
At zero rater severity, a person at that position has equal probabilities for
the two adjacent categories shown in the label. Those probabilities need not
each be 50% when other categories exist. These are neither expected-score
half-points nor predictive intervals. For another rater, add that rater's
severity to the boundary, propagating its uncertainty in any numerical analysis.
Zero severity remains the figure's reference even when all raters have nonzero
estimates or anchors. The [Facets Wright-map documentation](https://www.winsteps.com/facetman64/table6_0.htm)
illustrates the facet-orientation convention; its expected-score scale column
has a different interpretation from this boundary panel.

`facets = (:person, :item)` chooses panels and their order. Set
`include_thresholds = false` to omit boundaries; otherwise boundaries for every
item are included independently of facet selection. All declared category
transitions remain present, even when a category has no observed scores.
More than 60 individual positions raises an error. Narrow the facet selection, omit
boundaries, or explicitly increase `max_levels` and adjust `size = (1600, 900)`.
No levels are silently dropped. GMFRM and MGMFRM fits are explicitly unsupported.

The map uses all retained draws without random selection or refitting. The same
call accepts `load_fit_cache("analysis-fit.jls")`; the returned Figure is editable.
`wright_map_data(fit_result; interval = 0.95)` supplies matching numerical rows.
In threshold rows, `status` describes the step constraint while `is_fixed` and
`fixed_value` describe the full item-step position. A derived step is uncertain;
even a fixed binary step has an uncertain position when its item is estimated.

### Person histogram overview

To see where a cohort is located without labelling every person, use a
horizontal histogram beside the existing item and rater panels:

```julia
open("wright-histogram-note.txt", "w") do note
    figure = BayesianMGMFRM.plot_wright(fit_result;
        person_display = :histogram, bins = 10, annotation_io = note)
    save("wright-histogram.svg", figure)
end
```

Each person contributes **one posterior median**. The horizontal axis counts
people; the vertical axis retains the common logit scale. This is a distribution
of estimated person locations, which are affected by prior shrinkage. It is
neither a population density nor a histogram of all posterior draws, and it
does not show uncertainty about each person or the bin counts. Use the default
`person_display = :intervals` to inspect individual credible intervals.
This arrangement is inspired by the person-frequency column in
[FACETS `Vertical=`](https://www.winsteps.com/facetman64/vertical.htm); it does
not reproduce FACETS estimation or its expected-score scale column.

`bins` can be a positive integer or an explicit vector of increasing finite
edges, such as `bins = [-3.0, -1.0, 0.0, 1.0, 3.0]`. Explicit edges must cover
every person median; a narrow range raises an error rather than dropping people.
Each bin includes its lower edge and excludes its upper edge, except the last
includes its upper edge. With unequal widths, bar length still shows the
**count**, not count per logit; compare counts rather than bar areas. Without
`bins`, use `min(20, ceil(Int, sqrt(n_persons)))` equal-width bins over the median
range. If all medians coincide, that range is expanded by 0.5 logits on each
side. Binning is a display choice; inspect how a different width changes the
apparent pattern before drawing conclusions about distribution shape.

All people in the person facet are included. Their aggregate count does not
use the `max_levels` allowance for individually displayed positions; rater,
item and boundary positions still do. Histogram mode requires the person facet.
The full note records the exact edges, counts and diagnostic status. In report
bundles, use `figures = (wright = (person_display = :histogram, bins = 10),)`.
The figure JSON retains `data.histogram` and all numerical `data.rows`, including
every person's label and interval. Reusing the options after `load_fit_cache`
reproduces the counts. See the [gallery example](visualization-gallery.md#Wright-Map:-locate-the-facets).

## Pathway map

A Pathway map adds a response-fit axis to the facet locations. Use it to identify
response patterns for closer inspection at a given ability, severity or difficulty:

```julia
using BayesianMGMFRM, CairoMakie
using BayesianMGMFRM.Legacy
open("pathway-map-note.txt", "w") do note
    figure = BayesianMGMFRM.plot_pathway(fit_result;
        facets = (:rater, :item), metric = :outfit, interval = 0.99,
        annotation_io = note)
    save("pathway-map.svg", figure)
end
```

The default `metric = :infit` shows an information-weighted residual mean square;
`:outfit` gives each rating's squared standardized residual equal weight. The
latter is more sensitive to unexpected ratings with low predictive variance.
For each retained parameter draw, the calculation uses observed scores, their
conditional expected scores and variances. The resulting fit statistics and
facet locations are summarized with marginal medians and central intervals.
Thus a cross shows **two separate marginal intervals, not a joint credible
region**. The line at 1 is a model reference, not an automatic acceptance rule.
These quantities are not standardized ZSTD and have no automatic −2/+2 cutoffs.

All selected panels share both axes. Original facet order and identified logit
signs are retained. Diamonds mark fixed locations, which have no vertical
uncertainty; a diamond can still have a horizontal fit interval because the
other model parameters remain uncertain. External anchor uncertainty is excluded.
Labels show each level's contributing rating count, `n`. Orange marks with `*`
identify numerical flags, described by level in the external note. In particular,
tiny conditional variances are clipped in the existing statistic. Inspect the
numerical rows before interpreting these cases:

```julia
rows = diagnostic_map_data(fit_result; facets = (:rater, :item),
    metrics = :outfit, include_thresholds = false, interval = 0.99, min_n = 1)
```

The plot uses these rows' `fit_median` and `logit_median`, their lower/upper
bounds, counts and flags. `min_n` is a minimum number of contributing ratings;
if a selected level falls below it, missing summaries cause an error. Nonfinite
summaries also fail explicitly. No levels or bad values are silently omitted.
The default limit is 60 selected levels; narrow `facets` or explicitly increase
`max_levels` and `size`. With crowded or coincident labels, select fewer facets
and edit the returned Figure before publication.

All retained draws are used without random selection or fitting. Whole-fit MCMC
warnings accompany every selection in the external note. Same-data residual
screening does not establish convergence, bias or a preferred model family.
Reusing identical options after `load_fit_cache` reproduces the numerical inputs.
To export the figure, inputs and notes together:

```julia
save_fit_report_bundle("pathway-report", fit_result;
    figures = (pathway = (facets = (:rater, :item), metric = :outfit),),
    posterior_lower = 0.005, posterior_upper = 0.995)
```

These report bounds set 99% central intervals on **both axes**. Set interval
bounds on the bundle call, not inside `figures.pathway`. The bundle includes
PDF/SVG, full numerical JSON with fixed-location flags, and matching external
titles/notes. Report predictive-draw options do not subsample the Pathway inputs.

This API supports stable **unidimensional MFRM RSM/PCM**. Generalized and
multidimensional inputs raise an error. A person's pooled residual fit is not
inherently dimension-specific; pure-Q subsets need an explicit conditional
estimand, and mixed-Q responses have no unique attribution to one dimension.
See the [Pathway gallery](visualization-gallery.md#Pathway-Map:-connect-location-with-response-patterns)
for an artificial illustration and reading examples.

## Fixed coordinates and anchors

Start with [references and anchors](learning-guide.md#references-and-anchors)
to decide whether to fix an external value and inspect it before fitting.

For a stable MFRM fit with exact item or rater hard anchors, inspect the public
report directly:

```julia
report = fit_report(fit_result; view = :public)
report.fixed_coordinates.rows
report.fixed_coordinates.warning_rows
```

The rows include both default reference coordinates and declared hard anchors.
Every row states that the coordinate is unsampled, prior-free, and not a
posterior estimate. A hard-anchor fit contributes two baseline warnings to the
structured report and to the prominent `Warnings` block in
`fit_report_markdown(report)`: one marks fixed coordinates as constants, and
the other states that `BayesianMGMFRM.Legacy.MFRMPrior` remains zero-centered on free identified
coordinates. Thus changing an anchor value can change prior and posterior
predictions even when a likelihood-equivalent reparameterization exists. The
fixed-value warning also states that uncertainty from an externally estimated
anchor is not propagated into this fit.
When two or more anchors occur in the same facet, a third warning states that
within-facet contrasts have been fixed and require contamination or drift
sensitivity; one rater plus one item anchor does not trigger that warning.
Posterior-summary rows continue to contain only estimated coordinates.

The same stable MFRM report includes practitioner-facing category and rater
sections by default:

```julia
report = fit_report(
    fit_result;
    view = :public,
    category_functioning_min_count = 5,
    rater_severity_rope = nothing,
)
report.category_functioning.usage_rows
report.category_functioning.threshold_rows
report.rater_homogeneity.contrast_rows
```

Category flags are review prompts, not an automatic category-collapse,
recoding, or refitting rule; any flagged rows contribute one aggregate warning.
No universal severity ROPE is assumed for rater contrasts. The default
`rater_overlap_unit = :person_item` is a proxy rather than proof that two raters
scored the identical response when repeated occasions exist; use
`:response_id` or `:response_item` with declared response identifiers when
common-response linking is the intended claim. Each contrast labels its rater
coordinates as `reference_zero`, `hard_anchor`, or `estimated`. A contrast
between two fixed coordinates is an exact constant rather than a posterior
estimate: `n_uncertainty_draws` is zero, the interval is not applicable, and
its interval probability and quantile-probability fields are missing;
sign/ROPE probabilities are deterministic. With one fixed coordinate,
posterior uncertainty comes only from the estimated coordinate. Set
`include_category_functioning = false` or
`include_rater_homogeneity = false` to disable either section independently.
For a one-rater fit, the rater section is still computed but contains zero
contrast rows and reports `not_applicable_single_rater`; an empty comparison is
not evidence of rater homogeneity. Generalized fits do not request these
stable-only sections by default, and an explicit request returns `unsupported`.
Public JSON, table, and bundle exports preserve the zero-row contrast table.
Markdown keeps the section summary but omits empty table previews by default;
use `fit_report_markdown(report; include_empty = true)` when an explicit
zero-row table marker is required.

With `thresholds = :partial_credit`, a declared but unobserved endpoint remains
in category usage rows as `observed_flag = :skipped`, while item-specific step
rows continue to cover the complete declared scale. This is a review prompt,
not authorization to narrow the scale or collapse the category.

## Running chains concurrently

Scalar MFRM and the shared independent generalized AdvancedHMC routes accept
`chain_execution=:threads`. Start Julia with several worker threads, for example
`julia --threads=4 --project=your-analysis-project`. Then use your chosen model,
prior and sampling settings:

```julia
monitor = SamplingProgress()
fitted = fit(spec; prior, backend=:advancedhmc, chains=4,
    warmup=1500, ndraws=4000, seed=42,
    chain_execution=:threads, max_parallel_chains=4, progress=monitor)
```

Standard isometric additive-facet specifications and scale-identified
multidimensional targets default to `chain_execution=:auto`, which selects
`:threads` automatically when Julia has multiple default-pool threads and
`chains > 1`, or `:serial` on a single thread. Legacy reference-anchored routes
default to `chain_execution=:serial` to preserve previous random-number
streams, and also accept `:threads` or `:auto` explicitly. Threaded mode derives a distinct MersenneTwister
seed for each chain in chain order, records the seeds and actual worker count,
and gives each active chain its own target, derivative workspace and adaptation.
On the same source/environment, changing `max_parallel_chains` preserves those
chain streams and output order. Using threaded mode with a cap of one provides
a serial reference for that mode; its draws differ from legacy serial mode even
with the same top-level seed. This is not a different posterior target.

Actual concurrency is the minimum of `chains`, `max_parallel_chains` and Julia's
default-pool thread count. The cap defaults to the requested number of chains.
A one-thread Julia session therefore runs one chain at a time. Each concurrent
chain requires working memory, so lower the cap for large data. Sampling can
speed up when cores and memory are available; initialization, diagnostics and
saving still take time. More cores do not guarantee proportional speedup.
If BLAS is independently multithreaded, choose its thread count in your analysis
environment to avoid competing thread pools; the package does not change it.

The shared routes include independent GMFRM/MGMFRM and normalized
MGMFRM, including the D1 slope-restriction/mean-profile wrappers. Correlated
wrappers, fixed-coefficient multidimensional MFRM, separate modules,
Turing and CmdStan do not expose this concurrency option. Ordinary `fit(spec)`
still defaults to random-walk sampling; request `backend=:advancedhmc` explicitly.

Warmup, diagnostics and saved draws retain chain/iteration identity. On failure
or interruption, running workers cooperate to stop at a transition boundary and
are joined before the call exits; no partial fit is returned. This is not a
checkpoint/resume mechanism. Automatic cache requests distinguish threaded RNG
partitioning from legacy serial mode; worker caps do not change the cache key.
A cache hit retains the actual execution metadata of the fit that produced it.

## Sampling progress

For a compact bar across all chains, pass a [`SamplingProgress`](@ref) object
to the AdvancedHMC fitter. Use the model, prior and sampling settings chosen
for your analysis; the progress option does not choose them:

```julia
monitor = SamplingProgress(path="sampling-progress.json")
fitted = fit(spec; prior, backend=:advancedhmc, chains=4,
    warmup=1500, ndraws=4000, seed=42, progress=monitor)
progress_snapshot(monitor)
```

An illustrative intermediate display is:

```text
Sampling [######--------------] 31.4% | chain 2/4 | warmup 1408/1500 | ... | running
```

The denominator is `chains * (warmup + ndraws)`: 22,000 transitions in this
example. Warmup adapts the sampler and is separate from retained posterior
draws. The percentage is **iteration completion**, not a convergence score or
the percentage of elapsed time. Initialization, diagnostics and saving have
no invented iteration counts. `sampling_complete` at 100% means sampling has
finished; the fit can still be processing its output. Review diagnostics and
precision before interpretation.

For concurrent chains, the percentage sums the completed transitions of every
chain; `chain_completed` contains the immutable per-chain counts. The displayed
chain and phase identify the latest event, not the only active chain. Boolean
`progress=true` in threaded mode selects this aggregate monitor.

The same option reaches the shared AdvancedHMC runner used by
`BayesianMGMFRM.Models.fit`, including normalized mean-profile fits.
Structured monitoring is currently unavailable for random-walk, Turing and
CmdStan fits; these reject the monitor. Boolean `progress=true/false` keeps
the original backend behavior. Separate modules have their own
interfaces and are not covered by this shared-runner guarantee.

Use `SamplingProgress(io=nothing)` for an in-memory monitor without printing,
or also supply `path` for another process to read. The optional JSON file is a
last-event snapshot, replaced atomically; it contains counts, phase, elapsed
seconds, update timestamp and status, without posterior parameter values.
Its destination must be new. In another Julia task, call
[`progress_snapshot`](@ref) while fitting. The monitor itself does not launch
an asynchronous fit, resume a fit, or attach to an already running process.

Output is throttled to once per second by default (`interval=1.0`), with phase
boundaries and termination always shown. Terminals update a single line;
redirected logs use plain lines. A failed output disables that destination and
records an `output_errors` entry while sampling continues. Sampling exceptions
retain the completed count and record `failed` or `interrupted`. A killed
process cannot publish a final status: an old timestamp is not proof of a live
sampler. Create a new monitor for each fit. Cache hits perform no sampling and
leave an unused monitor `idle`; monitor settings do not enter fit cache keys.

## Backends and Sampler Controls

For a complete parameter, default-value, and diagnostic crosswalk from **`brms`**,
**`rstan`**, and **`cmdstanr`** (`adapt_delta` ↔ `target_accept`,
`max_treedepth` ↔ `max_depth`, `iter` vs. post-warmup `ndraws`, and `E-BFMI`
`min_bfmi = 0.30` qualification), see
[Migrating from Stan and brms: Controls, Defaults, and Diagnostics](migration-stan-brms.md).

Backend choice does not by itself establish statistical accuracy. Compare the
same likelihood, identified scale and normalized prior, including Jacobians,
before comparing fitted summaries. The Julia NUTS engine here is
`:advancedhmc`; `:julia` below names a different, random-walk sampler.
Use R-hat, bulk/tail ESS, sampler warnings and the MCSE of the actual means,
contrasts and interval endpoints you intend to interpret. An apparently smooth
density or surface is not a numerical-precision check. Under the MCMC central
limit approximation, mean MCSE scales with posterior SD divided by the square
root of effective sample size; see the
[Stan reference manual](https://mc-stan.org/docs/reference-manual/analysis.html).
This does not bound bias from unexplored posterior regions or model misspecification.

Existing repository comparisons support only their recorded targets, versions
and precision criteria. They do not establish universal engine equivalence or a
Julia speed advantage. A useful speed comparison measures time to the same
declared precision, separates compilation/loading from sampling and reporting,
and retains failures. Equal retained draw counts alone are insufficient.

[`fit`](@ref) supports:

- `backend = :julia` for a simple random-walk Metropolis implementation;
- `backend = :advancedhmc` for direct AdvancedHMC/NUTS sampling;
- `backend = :turing` for the package target wrapped in Turing/NUTS;
- `backend = :cmdstan` for stable MFRM/RSM/PCM and both guarded generalized
  configurations through an external CmdStan installation. Use
  `fit(spec)` for scalar GMFRM and `BayesianMGMFRM.Models.fit` for fixed-Q MGMFRM.

Turing is optional. Add it to your analysis environment, then load it before
requesting that backend:

```julia
using Pkg
Pkg.add("Turing")  # Once in this analysis environment.
using BayesianMGMFRM
using BayesianMGMFRM.Legacy
import Turing
# fit(spec; backend=:turing, ...)  # Choose the usual model and sampler controls.
```

Ordinary input, AdvancedHMC fitting and saved-result reading do not require
Turing. `import Turing` loads the backend without introducing its exported names;
if you use `using Turing`, call `BayesianMGMFRM.fit` explicitly to avoid the shared
`fit` name. Loading it does not change the default sampler or fitted model. A missing
extension produces an explicit error instead of selecting a different backend.
Keep the original environment for historical native caches; this dependency
change is not a promise of compatibility with every saved analysis.

Run `cmdstan_backend_check()` to inspect CmdStan, `stanc`, `make`, and C++
compiler availability without compiling a model. The first fit for a supported
family compiles its package-owned Stan model into a temporary machine-local
cache. It uses the same Julia raw/identified parameter order and prior scales, imports the
standard CmdStan sampler columns, and checks generated pointwise log likelihoods
against Julia at every retained draw. `target_accept` maps to CmdStan's
`adapt delta`; thinning remains one. CmdStan failures raise `CmdStanError`
instead of being converted to a missing result.

Supply a new empty `cmdstan_cache_dir` for each CmdStan fit. Compiled-model
reuse is currently disabled pending verified build evidence; a populated
directory is preserved and rejected, as is a symlink root. The default
directory cannot be reused after a build attempt leaves files. A fresh model
directory does not isolate CmdStan's shared build products or verify build provenance.

`MAKE` selects one executable name or path, not a shell command with arguments.
Compilation requires `MAKEFILES`, `MAKEFLAGS`, and `GNUMAKEFLAGS` to be unset
or exactly empty; even whitespace or parallel-build flags are rejected. The
readiness check does not enforce this compile-time policy. See
[`cmdstan_backend_check`](@ref) for discovery and toolchain details.

For both guarded generalized families, every retained raw draw is transformed
through the Julia identification map before the common fit, diagnostics, and
prediction interfaces are built. Unwrapped MGMFRM specifications remain fixed-Q
with identity correlation. The [explicit correlated MGMFRM](experimental.md#Correlated-MGMFRM:-explicit-fitting-and-saved-results)
uses a separate result type and currently supports summaries, diagnostics, MCSE
and manual caches, plus prior and conditional existing-row posterior prediction.
Reader-facing reports, tables and optional CairoMakie figures retain the saved
prior, model identity and sampling warnings.
`cached_fit` and parallel chain execution are not
yet connected to CmdStan. CmdStan remains optional for package
installation, and no backend is declared faster or more accurate without a
same-target analysis.

Use short runs only to verify wiring. For substantive work, choose the number
of chains, warmup, retained draws, target acceptance, tree depth, metric, and
initialization strategy before examining the results. Record a seed when exact
replay is part of the analysis plan.

The [standard runnable examples](examples.md) use Julia NUTS, with saved-fit
reload and optional figures. The [Stan adapter](stan-adapter.md) handles matching
external models. The older reference-coded example and its `--cmdstan` option
remain under `examples/legacy/`.

Sampler success is necessary but not sufficient. Review:

- [`sampler_diagnostics`](@ref) for acceptance and HMC warnings;
- [`mcmc_diagnostics`](@ref) for parameter-level R-hat and ESS;
- [`posterior_mcse`](@ref) for on-demand mean, SD, and quantile simulation
  error after convergence review;
- [`parameter_block_diagnostics`](@ref) for block-level summaries;
- [`diagnostics`](@ref) for the compact overall status;
- prior and posterior predictive checks, calibration, and sensitivity results.

Very short chains commonly produce unreliable R-hat and ESS values even when
the example completes without an exception.

Inspect warmup separately from the retained posterior draws:

```julia
sampler_diagnostics(fit_result)                  # retained draws (default)
sampler_diagnostics(fit_result; phase = :warmup) # warmup events by chain
```

New AdvancedHMC, Turing and CmdStan fits record warmup iteration counts,
divergences, maximum-tree-depth hits and nonfinite log densities. Generalized
GMFRM/MGMFRM fits support AdvancedHMC and CmdStan. Random-walk fits record
`n_nonfinite_proposals` during burn-in, with no proposal-scale adaptation.
Their divergence, tree-depth and nonfinite-log-density fields are `missing`
because those NUTS statistics do not apply. The rows distinguish
`coverage = :recorded`, `:not_run` when `warmup = 0`, and `:not_recorded` for
fits without recorded history. Unavailable counts are `missing`.
Warmup events do not contribute to posterior summaries, R-hat/ESS or retained
sampler warning flags, and have no automatic pass/fail rule.

Turing adapts for exactly `warmup` transitions per chain, independently of
`ndraws`; `warmup = 0` disables adaptation. The initial state and every adapting
transition are excluded from posterior draws. Older Turing fits without
`sampler_controls.nadapts` used an automatic adaptation length tied to `ndraws`
and could include adapting transitions. Their warmup history is reported as
`:not_recorded`, even if zero warmup was requested. Re-estimate those fits for
analysis under the corrected schedule. Turing cache request keys distinguish
the corrected controls; `cached_fit(...; refresh = true)` replaces an older
cache through a new fit. Manual loading preserves historical draws and metadata.

`save_fit_cache` preserves these compact summaries and `load_fit_cache` restores
them; warmup parameter draws are not saved. Existing caches remain readable.
For GMFRM/MGMFRM, `coverage = :recorded` confirms these chain-level totals;
it does not mean that an iteration-by-iteration adaptation history is available.
The fit cache does not retain the adapted mass matrix or warmup step-size
history. `sampler_controls.step_size` is the requested initial step size;
the retained `sampler_stats` rows contain the step sizes actually used during
sampling. A cache refresh collects the same supported summaries, not the
missing adaptation history or metric.

For future AdvancedHMC and CmdStan comparisons, the repository provides an opt-in research
helper for independent fixed-Q MGMFRM. From the repository root, use the same
fit options as the planned ordinary fit:

```julia
include("scripts/mgmfrm_adaptation_record.jl")
fitted = MGMFRMAdaptationRecord.fit_recorded("adaptation-run-001", spec;
    fit_options...)
```

`fit_options` is a named tuple of ordinary `Models.fit` keywords, including
the prior, seed, warmup/retained lengths and other controls chosen for the study.
The helper returns the ordinary fit and creates a new directory containing
`fit.jls` and `adaptation.json`; an existing directory is an error. This is a
repository helper, not an exported package API or an automatic cache refresh.
AdvancedHMC supports raw and `:orthogonal_person_mean_item_offset` sampling
coordinates; CmdStan supports raw coordinates. Both support unit, diagonal and
dense metrics. Adapted metric recording needs CmdStan 2.34 or later. Correlated
models and private sampler overrides are outside the helper's scope.

The JSON records actual chain starts before and after the coordinate transform,
every warmup and retained transition's sampler statistics,
the retained kernel, coordinate order, model/data/prior
identity, controls, environment/source hashes and the saved fit's SHA-256.
AdvancedHMC copies inverse mass matrices when they change.
`iteration` counts from one through warmup and retained sampling together;
`phase` marks their boundary. For AdvancedHMC, `metric_used` and `metric_after`
are one-based indices into `metrics`. The former was used by that transition;
the latter follows its adaptation update and is used by the next transition.
The row's `step_size` was used by the completed transition, so it must not be
paired with `metric_after` as though both preceded adaptation. Dense matrices
are JSON arrays of rows; diagonal/unit metrics are diagonal vectors, all in
`sampling_names` order. Rotated person coordinates are numbered means/contrasts,
not individually labelled person abilities. Item offsets are distinguished from
raw item parameters. The prior remains defined on the original raw coordinates.
The input signature is a decimal string; other integers outside the exact
Float64 integer range, including large seeds or nested identifiers, are also
decimal strings to prevent precision loss in JSON consumers.

With `backend = :cmdstan`, the helper also preserves the native chain CSV files
(including warmup parameter rows), input/init JSON and adapted metric JSON,
each with a hash. CmdStan compilation uses a new `compile` subdirectory unless
the caller supplies a different fresh `cmdstan_cache_dir`. The record retains
actual per-chain seeds, command arguments and executable hashes. The
[official metric JSON output](https://mc-stan.org/docs/cmdstan-guide/mcmc_config.html#adaptation)
is requested with `save_metric=1` and 18 significant digits; rounded CSV metric
comments are not treated as the exact adapted matrix. When warmup is zero,
adaptation is disabled and the adapter supplies no metric file, so the record
explicitly identifies the metric as the command's default identity.
Dense metric entries are preserved as written, including tiny floating-point
asymmetry. Parsing checks approximate symmetry with relative tolerance
`sqrt(eps(Float64))`, positive definiteness using the lower triangle, and records
the maximum asymmetry; it does not silently symmetrize the saved matrix.

CmdStan's warmup metric history is unavailable: warmup `metric_used` and
`metric_after` are `null`, while retained rows reference the final metric.
Energy errors and `is_accept` remain unavailable. `stan_lp` is the native
`lp__` value, which omits constants; the record's `log_density` remains `null`
rather than representing it as the Julia-evaluated density saved in the fit.
The original CSV is copied before result parsing, including partial output
when a sampling command fails. Saving it does not make a failed attempt complete.

A completed recording requires `status = "complete"`; this describes recording
success, not convergence or calibration. Caught errors preserve a `failed`
record and rethrow the error. Abrupt process termination may leave only the
initial `started` record. AdvancedHMC warmup positions, tree states and RNG
checkpoints are not recorded, so this is not an exact mid-chain restart facility. It cannot
recover missing history from an old fit. Enable recording when creating a new fit if the analysis needs these
adaptation details.

To inspect a completed record without fitting, use the repository review helper:

```julia
include("scripts/mgmfrm_adaptation_review.jl")
review = MGMFRMAdaptationReview.review("adaptation-run-001"; tail_fraction=0.2)
review.chains[1].late_warmup
```

For a JSON file, run
`julia --project=. scripts/mgmfrm_adaptation_review.jl adaptation-run-001 review.json`.
The command refuses an existing output file. Input records and caches are read
only. As with `load_fit_cache`, use trusted local Julia caches.
The review requires a complete v1 record and checks the cache hash before
loading it, then compares model/data/prior identity, controls, coordinate order,
initial-state transforms, chain layout, retained statistics, compact warmup
counts and metric timing. CmdStan CSV/data/init/metric files are hash-checked and
reparsed; their retained parameter values are compared with the cache.
Historical environment/source hashes remain provenance and need not match the
current checkout. This checks saved correspondence, not authenticity of an
arbitrarily edited bundle or the availability of its original executable.

Each chain reports whole warmup, its final `ceil(warmup * tail_fraction)`
iterations, and retained sampling separately. The default final 20% is a
descriptive window, not a claim that backend adaptation schedules align.
Summaries include numerical errors, maximum-depth hits, step sizes and acceptance
statistics, with separate counts for unavailable and nonfinite values.
CmdStan density uses `stan_lp`; acceptance statistics are not proportions of
states that moved. Missing warmup metric history remains `null` for update counts,
even when warmup was zero. Zero warmup has empty windows, not a successful
adaptation verdict. Final metric summaries refer to the recorded sampling
coordinates. No warmup threshold, convergence verdict, or calibration acceptance
is assigned; incomplete records and inconsistent bundles raise an error.

Turing temporarily buffers warmup transitions to produce the counts, then
keeps only the chain summaries. Recording preserves the corrected adaptation
schedule, retained draws and RNG stream. A corrected Turing cache created before
recording was added remains reusable with unavailable history; refresh it only
if that history is needed.
`cached_fit` can reuse an older cache with unavailable warmup history; request
`refresh = true` to collect it in a new fit. CmdStan fits can be saved/loaded
explicitly, but automatic `cached_fit` remains limited to its supported Julia
backends.

For random-walk fits, `sampler_diagnostics(fit)` reports
`n_nonfinite_proposals`: proposals with non-finite parameters or log density
are rejected while retaining the last valid state. The count covers retained
iterations and is distinct from NUTS divergences. It is `missing` for older
fits without this telemetry and for other samplers. Such proposals trigger a
sampler warning in `diagnostics(fit)`. Use `phase = :warmup` to see the separate
burn-in count. Warmup-only rejections do not trigger retained-draw warnings.
Random walk stores only one warmup counter per chain; recording preserves
retained draws and the RNG stream.

Failures during chain initialization, sampling and retained-output
validation identify the backend, chain and phase. Unexpected exceptions retain
their original cause and backtrace; initialization and output validation errors
keep their `ArgumentError` type with context added to the message. CmdStan
per-chain command and parser failures preserve the existing
`CmdStanError.stage` and `.reason` categories. A failed chain aborts the fit;
completed chains are not returned as a successful partial fit.
The `sampling` stage covers the library sampling call, including warmup and
retained transitions; an exception does not by itself identify the exact
iteration or whether adaptation had finished. If fitting fails inside
`cached_fit`, no new result is saved. With `refresh = true`, the previous cache
remains available unchanged.

The package's gradient, sampler and CmdStan adapters rethrow Julia
`InterruptException`, `OutOfMemoryError` and `StackOverflowError` as received.
`fit_report` also propagates these exceptions with the default section-error
capture policy.

On POSIX systems, each CmdStan build or sampling command runs in its own
process group. The adapter terminates remaining group members and waits for
its direct child on completion or interruption. This includes compiler and
wrapper descendants that stay in the group. On other systems, cleanup covers
the direct child only.

Julia's SIGINT policy is preserved. Capturable interrupts propagate as
`InterruptException`; default script SIGINT exits and explicit `exit()` calls
use an exit hook to clean up active commands. To catch SIGINT yourself in a
script, call `Base.exit_on_sigint(false)` before fitting. No completed command
is kept in the exit-cleanup registry.

Processes that create another session or process group escape this cleanup.
Forced Julia termination that bypasses exit hooks, such as SIGKILL, also
bypasses cleanup.

[`fit_metadata`](@ref) and [`diagnostics`](@ref) retain their complete existing
payload with the default `view = :full`. For a reader-facing structured result,
request `view = :public`. The public form identifies its schema, model family,
and stability level in a compact portable payload. Fit metadata
reports the fitted configuration's `estimation_status`.
Public generalized diagnostics retain raw-space, constrained-space, and
combined convergence metrics, parameter names, and scientific warning counts,
while omitting initialization identity hashes and repository artifact paths.
The public form is intended for tables and reports, while the full form remains
available when the complete fitting record is required.

## [Generalized Fitting](@id Experimental-Generalized-Fitting)

For specialized raw-coordinate and normalized-prior interfaces, use
the [Generalized Models](experimental.md) page for the scalar
item-discrimination × rater-consistency GMFRM and fixed-Q confirmatory MGMFRM
contracts, examples,
and migration guidance.

Scalar GMFRM accepts rater-specific steps (`thresholds=:partial_credit`, default) or shared steps (`thresholds=:rating_scale`). Fixed-Q MGMFRM requires `thresholds=:partial_credit`.
Both configurations require no anchors and no fitted DFF terms. Scalar GMFRM
uses `discrimination = :rater`; fixed-Q MGMFRM uses the compatibility selector
`discrimination = :none`. Use
`BayesianMGMFRM.Models.GeneralizedPrior` to vary the independent normal
scales on raw unconstrained coordinates. `GeneralizedPrior` does not accept
arbitrary direct-scale distributions. Separate normalized/profile-prior routes
have their own [explicit contracts](experimental.md#MGMFRM-prior-choice-and-comparable-scales). Run `BayesianMGMFRM.Models.prior_predictive_check` before
fitting to inspect score, category-use, and facet-range implications.
The legacy
`fit(spec; experimental = true)` form remains source-compatible, but
scalar GMFRM uses the supported `fit(spec)` entry point. Use
`BayesianMGMFRM.Models.fit` for the specialized fixed-Q configuration. For standard generalized specifications, use the unified
`mfrm_spec` and `fit` route described [above](#calculation-route).

## Predictive Checks and Model Comparison

Use [`prior_predictive_check`](@ref) before interpreting a fit and
[`posterior_predictive_check`](@ref) afterward. [`calibration_table`](@ref)
provides expected-score and category-probability calibration rows.
The [observed-versus-expected guide](api-workflow-diagnostics.md#observed-expected-calibration)
explains their conditioning, rating counts and expected-value intervals.

WAIC, LOO, PSIS-LOO, and K-fold summaries require a clearly stated prediction
target and compatible observations across compared models. Treat Pareto-k and
held-out diagnostics as part of the result. A numerical ranking alone is not a
scientific superiority claim.

Automatic [`kfold_refit`](@ref) and [`loo_refit`](@ref) validate every fold before
starting the first fit. Training observations must be exactly the heldout
complement, without overlap. K-fold must hold out each observation once;
LOO may target a subset or require no refits when no observations are flagged.
Declared split groups stay together, and fold IDs, counts and scored-row labels
must agree with the actual heldout rows and their order. Inconsistent edited or
loaded plans are rejected before sampling. Training specifications preserve
dimension names and match Q rows by item label. Training data retain the source
order of the observed person/rater/item levels, so removing or reordering rows
does not silently move reference-level raw-coordinate priors to another label.
Absent fitted levels still remain absent and cannot be scored by this path.

[`kfold_plan_diagnostics`](@ref) checks level availability. Its `passed` flag by
itself does not certify a valid partition or matching source dataset. Plan row
indices are positional: supply the data and row order used to define the plan.
This validation does not add new-level prediction or extend automatic refitting
to recorded normalized/correlated MGMFRM or fixed-coefficient multidimensional
MFRM results. For those supported routes, use the separate
[common refit-plan and saved-fold scoring workflow](common_prediction_comparison.md);
it prepares requests but does not automatically execute all fits.

## Reports and Reproducibility

[`fit_report`](@ref) collects metadata, diagnostics, design checks, posterior
summaries, predictive results, calibration, stable-MFRM category/rater
practitioner rows, and optional comparison rows.
It also includes a separate `warmup` table with chain-level adaptation counts
and recording status. Retrieve it with `fit_report_rows(report, :warmup)`;
public reports, Markdown, JSON tables and report bundles include it
automatically. The Markdown explanation distinguishes observed counts, no
requested warmup, and unavailable history. Missing counts remain JSON `null`
and blank Markdown cells. A `computed` warmup section means reporting
succeeded; it does not apply a warmup quality threshold or change retained
sampler warnings. Older reports without this section remain readable as saved.
The complete version-1 payload retains its fields for machine compatibility.
Use `fit_report(fit; view = :public)` or [`fit_report_public`](@ref) for a
portable report shared with readers. [`fit_report_markdown`](@ref) applies the
same projection. It preserves user-supplied person, rater, item, parameter,
category, and dimension labels, and its JSON-normalized content hash remains
stable after a save/load round trip.
Markdown tables use a common column order before and after reload: identifiers,
sampler coverage, estimates and uncertainty first, then other columns by name.
Report dossiers use the same order. JSON table fields and values are unchanged;
JSON object key order is not a display-order contract.
Report dossiers saved by v0.1.0 remain readable; loading converts them to the
same portable form before rendering or resaving.

Use [`fit_artifact`](@ref) for a hash-checked fit artifact and [`cached_fit`](@ref)
when cache identity is explicitly part of the workflow. The compatibility
default `view = :full` is the complete reproduction archive and can contain
repository- and environment-specific metadata; use
`fit_artifact(fit; view = :public)` when
sharing a reader-facing artifact. The same distinction applies to
[`model_manifest`](@ref) and [`fit_reproduction_manifest`](@ref): retain the
full view for a private reproduction record and request `view = :public` for a
portable public projection. A cache hit should be accepted only when model,
data, prior, initialization, backend, and sampler controls match the requested
fit.

[`sensitivity_comparison_summary`](@ref) also accepts `view = :public` for
compact reader-facing sensitivity results.

## Reports with figures

Load a saved fit and select the figures to include in the existing bundle:

```julia
using BayesianMGMFRM, CairoMakie
using BayesianMGMFRM.Legacy
restored = load_fit_cache("analysis-fit.jls")
save_fit_report_bundle("analysis-report", restored;
    view = :public,
    require_complete = true,
    figures = (
        posterior = (block = :rater,),
        diagnostics = (block = :rater,),
        predictive = (;),
        wright = (;),
    ),
    ndraws = 200,
    seed = 42,
)
```

This example selects a stable MFRM fit. It writes the ordinary JSON report and
tables, plus `figures/posterior.pdf`, `.svg`, `.json` and corresponding files
for the other selected figures. `fit_report.md` embeds the SVGs, explains the
uncertainty and diagnostics, and links to PDFs and numerical inputs. Each PDF
contains one figure; this does not create a combined PDF manuscript. Figure
numbers, titles and notes are written outside the image in the Markdown report.
Each numerical-input JSON also retains the exact `figure_title`, `caption` and
`annotation_text`; report bundles do not depend on captured terminal output.

Each figure entry accepts its usual selection and `size` options. Choose the
shared `posterior_lower`/`posterior_upper` central bounds (default 0.025/0.975),
`predictive_interval` (0.9), and `ndraws` or `draw_indices` on the bundle call.
Posterior and Wright figures use those posterior bounds. Predictive figures use
the exact category-summary rows already computed for the report, including
unobserved declared categories. Their intervals describe replicated category
proportions rather than uncertainty about a parameter. The local `seed`
(default 1) controls predictive simulation; use it instead of `rng` keywords
for a figure bundle. Rendering does not run MCMC or draw another predictive
sample. Diagnostic settings match the standalone plots; contradictory report
threshold overrides are rejected.

For GMFRM or MGMFRM, omit `wright`. An MGMFRM selection can be
`posterior = (block = :person, dimension = "communication")`, using the fit's
actual dimension label; the diagnostic entry accepts the same selection.
Generalized posterior figures default to model coordinates and diagnostics to
raw coordinates. The plotted subset and whole-fit warning remain visible.

Read or verify the output without CairoMakie:

```julia
report = load_fit_report_bundle("analysis-report"; require_complete = true)
manifest = load_fit_report_bundle("analysis-report"; return_manifest = true)
```

Figure bundles use manifest v2 and verify PDF, SVG and numerical-input hashes.
The JSON report/table formats and figure-free v1 bundles remain unchanged.
Older package readers reject v2. Numerical-input JSON includes the selected
coordinates and, for diagnostic figures, their retained values and chain/
iteration IDs. Keep this in mind when sharing row-level or person-labelled
outputs. Only files listed in the manifest are verified.

Keep the saved fit and analysis settings to regenerate a bundle in another
session. A summary-only JSON report cannot recreate traces; passing one with
`figures` gives an error directing you to the saved fit. To edit a native
Figure, use the existing `plot_*` functions on that fit, then save the edited
figure separately. See [figure editing](fitting.md#Posterior-interval-figures).

## FACETS-Compatible Descriptive Rows

[`facets_report`](@ref) and [`facets_compatibility_stats`](@ref) return a
separately labelled posterior-mean plugin summary for supported MFRM/RSM/PCM
fits. The rows use unit weights, Wright--Masters fourth-moment degrees of
freedom, and a capped Wilson--Hilferty transformation. They are approximate,
do not propagate full posterior uncertainty, and do not claim numerical
equivalence with FACETS. Generalized fits are rejected.

## Interpretation Boundary

- Diagnose rating-design support before interpreting facet differences.
- Separate statistical uncertainty from practical magnitude.
- Treat DFF output as screening unless a fitted, identified effect model is
  explicitly supported.
- Do not generalize fixed-Q results to exploratory multidimensional models.
- Report sampler warnings, prediction targets, prior choices, and unsupported
  model features alongside substantive results.

## [Fit a no-state three-outcome model](@id three-outcome-fitting)

Use `Models.ThreeIndicator` for the documented joint accentedness,
comprehension-difficulty and transcription-error model with 9/9/2 categories.
It retains the specified history and individual time slopes but has **no latent
time state**. The input contract requires complete outcome triples and the
specified recording/condition structure; it is not a general mixed-model formula.

Declare `prior=:reference`, `:steps` or `:combined` in `prepare`.
These are explicit choices, not generally validated empirical defaults.
Input consistency and a full-rank fixed design do not establish model
identification, prior suitability or scientific validity. Custom numerical
priors, latent states and migration of historical native archives are not provided.

| Setting | Common ordinal step means | Ordinal intercept / fixed-coefficient SD |
| --- | --- | --- |
| `:reference` | Eight zeros | 2 / 1 |
| `:steps` | Eight equally spaced values from −2 to 2 | 2 / 1 |
| `:combined` | Same as `:steps` | 1 / 0.5 |

Both ordinal step vectors have unit Gaussian SD before zero-sum centering.
Increasing prior means do **not** impose ordered steps. In the seven
orthonormal zero-sum coordinates, their mean is the projection of the
eight stated means, and covariance is the identity. The binary intercept
SD remains 2 and its fixed-coefficient SD remains 1. Cohort contrasts,
all covariance blocks, word/listener slopes and listener step-deviation
priors are unchanged. In particular, `:combined` narrows the ordinal
fixed time coefficient prior, not the individual listener time-slope prior.

The shifted means and additional shrinkage are application-specific assumptions.
Reduced endpoint concentration alone does not establish a better prior.
Predictor units determine the meaning of coefficient scales; evaluate these
assumptions and sensitivity for the intended contrasts and allocation.
The original explicit reference tuple documented in `prepare` remains accepted.

The installed example prepares the bundled **artificial** 165-event input and
names its fixed panel and contrasts. Preparation does not fit. Choose the
settings before running an analysis; the settings below illustrate the syntax,
not a promise of adequate precision or computation time.

```julia
using BayesianMGMFRM
using BayesianMGMFRM.Legacy
T = BayesianMGMFRM.Models.ThreeIndicator
include(joinpath(pkgdir(BayesianMGMFRM), "examples", "three_indicator_fit.jl"))
controls = (ndraws=1000, warmup=1000, step_size=0.03, target_accept=0.99,
    max_depth=10, metric=:diagonal, ad_backend=:ForwardDiff)
plan = prepare_three_indicator_example(;
    controls, chain_seeds=[6101, 6102, 6103, 6104])
context = T.report(plan)             # no sampling
context.listener_support.rows
context.prior
context.warnings

# This explicit call starts inference. Use a new output directory.
fit = T.fit(plan; directory="three-outcome-fit")
saved = T.summarize(fit)
answer = T.report(saved)
answer.rows
answer.listener_support
answer.prior
answer.prior_provenance
answer.warnings
answer.numerical_qualified
receipt = T.save_report("three-outcome-summary.json", saved)

# Trusted local native files, in the exact producing source/environment.
restored_fit = T.load_fit("three-outcome-fit")
# Read an already computed report without recomputing diagnostics and MCSE.
restored_report = T.load_report(receipt.path; expected_sha256=receipt.sha256)
```

For your own documented input, call `T.prepare(input; prior, controls,
chain_seeds, focal)` or the file method with `expected_sha256`. A matrix-valued
NamedTuple and a row-array JSON input are both accepted. The example shows the
explicit prior and focal definitions: panel events/weights, speaker pairs and
listener pairs with L1 and transformed position. The input's units and scoring
must match the meaning of those definitions. No empirical suitability is
inferred from matching the schema.

To prepare the same artificial example under a selected alternative, use
`prepare_three_indicator_example(; controls, chain_seeds=[6101,6102,6103,6104],
prior=:steps)` (or `:combined`). This changes no data and runs no sampler.
The example's default remains `:reference`; `T.prepare` itself requires an
explicit prior. Automatically constructed starts use the selected step-prior
mean; supplied starts retain their declared coordinates.

New computed reports store the prior name and all numerical prior settings,
and return `prior_provenance=:recorded`. Native plans bind the prior to the
chain records. Older recognized computed reports return their original
reference specification with `prior_provenance=:producer_reference` and a
warning: that setting is identified from their fixed producer, not from a
prior field in the original report. Portable saving preserves the original
source bytes. It cannot relabel or reweight an old fit under a new prior.

Preparation warns when a named listener contrast's position is outside that
listener's observed range for the specified stimulus L1, or that listener/L1
context has no observations. `T.report(plan).listener_support.rows` gives both
sides' labels, counts, observed bounds, requested positions and statuses.
The bounds include their endpoints; no observations means `nothing` bounds
and `:unobserved_context`, not evidence that the contrast is supported.

In the artificial example, the R1-minus-R3 CHN contrast at position 0.5 exceeds
both listeners' observed ranges of -0.4 to 0.4. Its three outcome intervals
describe extrapolation of the assumed linear trend. The JPN contrast at zero
lies within both listeners' position ranges. A range check does not establish
joint covariate overlap, causal comparability or model identification.
Extrapolation is allowed and the requested contrast is retained; numerical
qualification is a separate question. New computed reports preserve these
context rows through `save_report` and `load_report`. Older computed reports
without those rows explicitly return `listener_support.status=:not_recorded`;
their source summaries cannot recover the missing input ranges.

Use one Julia thread and one BLAS thread, and retain Project/Manifest and the
source. The native plan binds those settings. Completed and returned chains,
starts and failures are retained; a failed attempt is not automatically retried
or extended. `T.load_fit(directory; require_complete=false)` exposes completed
chains through `fit.saved`, but an incomplete fit cannot be summarized. These
records do not resume an interrupted sampler. Serialization is for trusted
local files only; use a computed JSON report for portable sharing.

The pointwise 95% intervals retain their mean and endpoint MCSE. The numerical
screen requires R-hat at most 1.01, ESS at least 400 and BFMI at least 0.3,
with probability MCSE at most 0.005 and other-scale MCSE at most 0.02. Inspect all
warnings, including divergences and tree-depth hits. Failure is retained; no
automatic adjustment makes a report qualify. An operationally successful short
fit can remain numerically unqualified. Numerical diagnostics alone cannot establish interval coverage or identification. `summarize` makes no engine
comparison; any previously computed comparison belongs to its own report.
