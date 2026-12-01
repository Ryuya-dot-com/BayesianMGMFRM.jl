# Development Roadmap

BayesianMGMFRM.jl helps analysts estimate performance and judge severity from
ratings. Development focuses on sharing interpretable results, designing panels
that allow judges to be compared, and measuring how precisely the data can
distinguish different patterns of judging. For the models,
priors and operations available in your version, see [Scope and Releases](scope.md).

## Using and sharing an analysis

- **From ratings to results.** The one-dimensional workflows cover rating-scale
  and partial-credit models, Bayesian and frequentist estimation, and contrasts
  between people, items or raters. A priority is to make installation, examples
  and the interpretation of uncertainty consistent across Julia and the R
  interface. [First analysis](first-analysis.md)
- **Reopening results.** A recipient needs the score scale, the original level
  IDs and the assumptions behind each estimate. One aim is to carry the
  analyst's column names into reports so that a reader can tell, for example,
  whether an item was a task, a question or a separately scored rubric
  criterion. [Preparing ratings](data-validation.md) · [Saving and reopening results](api-saved-reporting.md#saved-result-reproduction)
- **Comparing panels and populations.** Equating places results from different
  panels on a common scale. Plausible values propagate uncertainty in individual
  measurements into estimates for groups. The available methods depend on which
  item and category parameters the panels share. [Equating and population inference](equating-and-populations.md)

The scalar GMFRM can estimate item discrimination and rater consistency. The
default multiplier is 1.0 in the printed 2020 model, and 1.7 is available for
the Appendix specification. In fixed-Q models, the documented two-dimensional
designs and the dedicated unit-variance three-dimensional model have different
requirements. Check the model and design before interpreting a slope or
correlation. [Model equations](model-equations.md) · [Support by design](experimental.md#Support-tiers-for-fixed-Q-MGMFRM)

## Questions for further development

| Application | What users can examine now | What further work should establish |
| --- | --- | --- |
| Plan a scoring panel | Compare proposed allocations for a specified model, including how many performances are shared across judges. | How uncertainty in a chosen performance or judge contrast changes when the same rating budget is spread across more judges or fewer shared performances. |
| Compare models or dimensions | Compare predictions for the same ratings and examine correlations for a specified assignment of items to traits. | Which contrasts and correlations can be estimated precisely when few items measure a trait or few performances link judges. [Model comparison](common_prediction_comparison.md) · [Three-trait correlations](correlated-3d.md) |
| Analyse several facets or criteria | Fit named additive facets, or use joint ratings when the same performance receives several criterion scores. | Which combinations of tasks, criteria and judges support the intended comparison when some combinations are rarely observed. [Named facets](additive-facets.md) · [Joint ratings](joint-ratings.md) |
| Compare judging across groups or tasks | Estimate how the severity difference between two judges changes across groups of people or across scored tasks. | The precision of a specified contrast when group sizes or judge workloads are unequal. [Group contrasts](rater-group-effects.md) · [Interpreting contrasts](interpreting-results.md) |
| Study how judges use a rubric | Estimate the probability that a judge uses a common category-step profile for several separately scored criteria. | How often that interpretation is mistaken when the criteria have similar profiles or a judge favors middle scores. [Criterion collapse](criterion-collapse.md) |
| Track severity over time | Estimate a judge's change between scoring periods when performances link the periods. | How well the data resolve a short reversal or a lasting shift. If each performance is heard only once in a common order, the panel's overall change is confounded with the quality of later performances. [Rater drift](rater-drift.md) |

## Evidence from applications

In the Chopin piano competition example, the original overall marks allow
comparisons between judges who heard the same performance. The predicted frequency
of the highest mark depended on the prior. A single overall mark cannot show
how much a judge valued technique or expression. In speech assessment, separate
scores for the same recording allow a different question about the association
between criteria. These examples illustrate why the scoring unit matters when
choosing a model. [Interpreting results](interpreting-results.md) ·
[Evidence for model extensions](mgmfrm-research-roadmap.md)

Selected posterior summaries in the Chopin example agreed with direct Stan and
brms specifications at the reported Monte Carlo precision. Both specifications
use the Stan sampler. Comparisons with other software are most informative
when the scoring model, prior and reported quantity match. The worked ConQuest
example explains why agreement on fitted category counts can coexist with uncertainty about the
mechanism that produced them. [Category-use comparison](migration-facets-conquest.md#fitted-category-counts)
