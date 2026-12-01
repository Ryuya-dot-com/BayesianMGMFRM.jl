# Compare two groups on a shared rating scale

How much higher or lower is the receiving group's mean ability at the same level of practice? In this synthetic example, 120 writers each answer four or five of the same five items. The two groups overlap at every practice level. There are 514 scores on a 0–3 scale. Item IDs link the groups. Writer IDs link each person's scores to their group and practice level.

In Julia, the linked MMLE mean contrast on a common item and category-step scale
is supported for known item anchors or independent calibration with a full
covariance matrix. Julia also supports a Gaussian approximation to an independent
panel's Bayesian calibration and the grouped plausible-value operations below
for a single item facet with shared steps and common covariate slopes.
Julia MMLE also supports a receiving-panel mean defined by a fixed equal-weight
mean of selected common items, with fixed shared steps and population SD.
For an independent estimated reference mean, the two-fit `anchor_linking_summary` also propagates its sampling variance.
See [subset-mean linking](frequentist-mfrm.md#Link-panels-through-a-subset-mean).

## Declare the link and fit the model

The two CSV files ship with the package. The roster has one row per writer, including the group label and numeric practice covariate. The rating table has one row per observed score. These fixtures contain plain, comma-separated fields.

```julia
using BayesianMGMFRM
input = joinpath(pkgdir(BayesianMGMFRM), "examples", "data")
rows(name) = split.(readlines(joinpath(input, name))[2:end], ',')
y = rows("linked-ratings.csv")
r = rows("linked-roster.csv")
ratings = (id=String.(first.(y)), item=String.(getindex.(y, 2)), score=parse.(Int, last.(y)))
roster = (id=String.(first.(r)), study=String.(getindex.(r, 2)), practice=parse.(Float64, last.(r)))

link = (person=:id, score=:score, facets=(item=:item,), category_levels=0:3, steps=:global,
    fixed_calibration=(facets=(item=Dict("I1" => -0.8),),))
groups = (roster=roster, person=:id, group=:study, reference="reference",
    covariates=(:practice,), intercept=false)
m = fit(mfrm_spec(ratings; link..., population=groups, prior=:none); method=:mmle, quad_points=81)
qualify(m)
contrast(m; group="receiving", reference="reference")
```

The receiving-group mean is **0.470 logits higher** at equal practice (95% Wald
interval 0.135 to 0.806). The interval conditions on I1's supplied value. If that value came from
an independent calibration sample, transfer its sampling covariance as described
below.

### Joint Bayesian estimation and plausible values

For the Bayesian analysis of the same ratings, keep the measurement link and
group model and specify priors for the free coefficients and SDs.

```julia
using BayesianMGMFRM.Distributions: Normal, LogNormal
population = (;groups..., coefficient_prior=Normal(0, 1.1), sd_prior=LogNormal(0, 0.5),
    person_coordinates=(information_cutoff=5.0,))
model = mfrm_spec(ratings; link..., population,
    prior_sd=(facets=(item=1.0,), step=0.75))
f = fit(model; method=:nuts, chains=4, warmup=400, ndraws=800, seed=2602, target_accept=0.93)
qualify(f)
```

| Component | Interpretation in this example |
| --- | --- |
| Location and unit | The reference-group mean at practice zero is fixed at zero. The ability coefficient for each adjacent-category logit is fixed at one. Both population SDs are estimated. |
| Item and step calibration | Item I1 is fixed at −0.8 logits in both groups. The other four locations and two independent contrasts for three shared, sum-zero steps are estimated jointly across groups. |
| Population | The model estimates the receiving-group mean at practice zero and one common practice slope. With parallel slopes the adjusted difference is the same at every shared practice value. |
| Computation | The optional information cutoff fixes each person's sampling coordinates before fitting. The example used centered coordinates for 51 writers and noncentered coordinates for 69. It does not set any writer's ability or determine the reporting scale. |

This saved example explicitly sets `intercept=false` to reproduce its original
reference-group mean constraint. For a connected structured design, `intercept=:auto`
estimates that mean with named hard anchors and fixes it at zero with external
`calibration`. Set `population.intercept` explicitly when comparing the two
methods so they use the same reference population model.

## Read the contrast and save the result

```julia
pv = plausible_values(f)
difference = contrast(pv; group="receiving", reference="reference")
cohort = contrast(pv; group="receiving", reference="reference", estimand=:cohort_mean)
@show difference.estimate difference.lower difference.upper difference.source_qualified
@show cohort.estimate cohort.lower cohort.upper cohort.mean_mcse
save_fit("linked-writers.jls", f)
```

In the reference run, the receiving-group mean was **0.477 logits higher** at equal practice (95% posterior interval 0.149 to 0.838). The group SDs were 0.654 for the reference group and 0.934 for the receiving group. Calling `contrast(f; group="receiving", reference="reference")` directly on the grouped Bayesian fit computes the same draw-paired group contrast. The contrast uses the group coefficient in each joint draw. Averaging individual plausible values would answer a different question about the sampled writers. The interval propagates uncertainty in the estimated measurement and population parameters, conditional on I1's specified value and the common item and step calibration. A panel-wide change in difficulty could mimic a group shift. Check the substantive basis for the common calibration before interpreting an applied contrast.

Use the default `estimand=:population_mean` to compare the groups at the same
practice level. Use `:cohort_mean` to ask how the actual writers in the two
groups compare, giving each writer equal weight at their observed practice.
Both use the same joint posterior draws. The cohort interval describes the
writers in these rosters. Inspect `mean_mcse`, `lower_mcse`, `upper_mcse`
and `mcse_status` to judge the simulation precision of the selected difference.
MMLE plausible values support the conditional adjusted comparison described below.

Start another Julia process in the same project environment and working directory. A native fit preserves joint states, IDs and sampler diagnostics.

```julia
using BayesianMGMFRM
saved = load_fit("linked-writers.jls")
difference = contrast(plausible_values(saved);
    group="receiving", reference="reference")
@show difference.n_draws difference.estimate difference.lower difference.upper difference.source_qualified
```

For the example the reopened contrast uses all 3,200 retained draws. For the MMLE fit `m`, conditional plausible values hold the fitted calibration and population parameters fixed. See [frequentist fitting and transfer of calibration uncertainty](frequentist-mfrm.md). For an existing TAM calibration or custom category scores, see [constructing and inspecting the category design](design-matrix-mrcml.md).

## [Four calibration and equating modes](@id four-equating-modes)

The model fixes the logit unit. Invariant anchor locations put both panels on a common origin.
Choose which quantities can change between panels and identify who supplied the calibration.

| Mode | Declaration | Interpretation |
| --- | --- | --- |
| Fixed facet location | `fixed_calibration=(facets=(item=Dict("I1"=>-0.8),),)` | Treats I1's location as known. The interval conditions on that value. |
| Fixed category steps | `fixed_calibration=(steps=(owner=:global, values=Dict(:global=>Dict(1=>-0.6, 2=>0.0, 3=>0.6))),)` | For scores 0–3, the three centered transitions are the same in both panels. Keys identify the upper category. |
| Fixed subset mean or sum | `fixed_calibration=(groups=[(block=:rater, levels=["R1","R2"], mean=0.0)],)` | Fixes an unweighted mean across named raters. Each rater can change while their mean stays fixed. This assumption supplies a link when raters are nested in panels. |
| Estimated external calibration | `calibration=(coordinates=anchors, covariance=V)` | The two-stage MMLE uses the source estimates and adds their joint sampling uncertainty to the group contrast. Bayesian NUTS updates a joint Gaussian calibration distribution with the receiving ratings. Use the same coordinate order on both axes of `V`. |

The R wrapper accepts named facet locations and subset constraints through
`fixed_calibration`. Use Julia for fixed category steps and joint external covariance.
The [worked MMLE transfer](frequentist-mfrm.md#Estimate-the-adjusted-group-difference-and-group-SDs)
shows how to extract coordinates and covariance from an independent source fit.

### Transfer the posterior from a Bayesian calibration sample

Use the reference writers above as a calibration sample. The other 60 writers
supply the receiving ratings. The mapping transfers the first item's location
and one global step from the qualified reference fit. Choose independent
coordinates by their model-scale names, available from
`BayesianMGMFRM.GlassBox.parameter_names(source_fit; scale=:model)`.

```julia
reference_ids = Set(roster.id[roster.study .== "reference"])
in_reference = [id in reference_ids for id in ratings.id]
select_ratings(mask) = (id=ratings.id[mask], item=ratings.item[mask], score=ratings.score[mask])
measurement = (person=:id, score=:score, facets=(item=:item,), steps=:global, category_levels=0:3)
source_model = mfrm_spec(select_ratings(in_reference); measurement..., prior=:default)
source_fit = fit(source_model; method=:nuts, chains=4, warmup=600, ndraws=1600,
    target_accept=0.93, seed=7632)
mapping = [(parameter="item[\"I1\"]", block=:item, level="I1"),
           (parameter="steps[:global,1]", block=:steps, owner=:global,
            level=:global, upper_category=1)]
transfer = anchor_linking_summary(source_fit; coordinates=mapping)
receiving_model = mfrm_spec(select_ratings(.!in_reference); measurement...,
    calibration=transfer, prior_sd=(person=1.0, facets=(item=1.0,), step=0.75),
    intercept=Normal(0,1))
receiving_fit = fit(receiving_model; method=:nuts, chains=4, warmup=600, ndraws=1600,
    target_accept=0.93, seed=7633)
qualify(receiving_fit)
```

The source means and full covariance are calculated from the same retained
draws. The receiving likelihood updates this joint Gaussian prior. Free
receiving coefficients have their own declared priors. Keep the same scale,
step convention and anchor meaning in both panels. Check whether the joint
source posterior is adequately represented by its mean and covariance,
especially if it is skewed or multimodal. A concurrent fit to both original
likelihoods provides a reference when this approximation matters. The source
hash, coordinate names and draw count travel with the receiving model and,
for a grouped fit, its joint plausible-value bundle.

**How much can anchor uncertainty change the interval?** In a split-sample
analysis of 30 common recordings, 66 listeners supplied the calibration. The receiving
analysis compared 20 additional listeners with the other 67 preliminary listeners.
The estimated difference in mean tendency to assign a higher accentedness score was
+0.306 logits. Its 95% Wald interval was [−0.249, 0.860] with the anchors treated
as fixed and [−0.352, 0.963] with their covariance included. Both intervals are
compatible with a difference in either direction.

A separate simulation generated 384 independent panel pairs with three common
items, two ratings per person and a true panel mean difference of +0.35 logits.
With stable items, 95% MMLE Wald intervals covered the difference in 277/384
pairs (72.1%) when source estimates were treated as fixed and 359/384 (93.5%)
after covariance propagation. When one item became 0.9 logits harder, the
propagated interval covered in 326/384 pairs (84.9%) and the mean bias was
−0.272 logits. The simulation evaluated frequentist intervals. Bayesian credible
intervals for Gaussian calibration have separate assumptions and evidence.

**How much information supports the population contrast?** In a separate
known-calibration binary study, 625 datasets each contained 30 people per group.
Reducing each person's responses from eight to three reduced the number of
plug-in MMLE plausible-value intervals that both passed diagnostics and covered
the true adjusted difference from 547/625 to 320/625. For joint Bayesian
contrasts the corresponding counts were 548/625 and 538/625, using the study's
fixed reference mean and specified priors. Count numerical failures when judging
how often a design delivers an interpretable interval.

## [Non-identifiability boundaries: group impact, DFF, drift, and rating mode](@id equating-identification-boundaries)

No statistical linking mode can separate two effects that enter every linked observation identically:

- **Group ability impact vs. uniform panel-wide DFF:** If every rater in a panel grades one examinee group uniformly more severely by $\Delta\bar{\rho}$ logits while that group's latent mean ability differs by $\Delta\mu_g$, the likelihood depends only on $\Delta\mu_g - \Delta\bar{\rho}$. Likewise, combining person-group regression (`population` / `predictors`) with `interactions` requires an invariant reference link; doubly centered rater-by-item `interactions` capture relative differential facet functioning around main effects, not a uniform panel-wide severity offset.
- **Uniform anchor drift and rating-mode offset ($\delta_{\text{vid}}$):** A common severity shift across all anchor raters/tasks between cohorts—or a systematic mode offset $\delta_{\text{vid}}$ when 2D video-recorded ratings are linked to live ratings without cross-mode linked performances—shifts the estimated receiving-group mean one-for-one. Temporal severity drift (`Models.RaterDrift` `RW1`) and local-dependence extensions (`person-testlet`, `StarAssociation`, `CriterionCollapse`) have model-specific assumptions and available operations; see [Scope and Releases](scope.md#dff-priors-and-non-goals).
