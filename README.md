# BayesianMGMFRM.jl

[![CI](https://github.com/Ryuya-dot-com/BayesianMGMFRM.jl/actions/workflows/CI.yml/badge.svg)](https://github.com/Ryuya-dot-com/BayesianMGMFRM.jl/actions/workflows/CI.yml)

When a performance receives a low score, how much does it matter who judged it?
BayesianMGMFRM.jl fits many-facet Rasch models to ratings. When judges score
overlapping sets of performances, you can compare their severity while accounting
for the people and tasks they rated. You can also estimate task difficulty and differences between performers.
The same approach can be used for scores
from speaking tests, music competitions and other performance assessments.

**[Compare two judges in a worked example](docs/src/first-analysis.md)** using
72 artificial ratings. You can read the result and figures without installing
software, or [install the Julia version used in the example](docs/src/installation.md)
to fit it yourself. R users can start with the [R walkthrough](interfaces/R/BayesianMGMFRM/README.md).
This development version (`0.2.0-DEV`) requires Julia 1.10.8 or newer.

![Estimated severity of three judges and the difference between R2 and R1](docs/src/assets/first-analysis-v02/posterior.png)

*Which judge is stricter? The right panel shows the estimated difference
R2 − R1. Its 90% credible interval runs from −0.50 to 0.75 logits. Both directions
are plausible given these ratings and the model.*

## Use your own ratings

Start with one row per score, identifying the person, task and judge. The
[data guide](docs/src/data-validation.md) shows how to read a ratings table,
map your column names and check whether the assignments connect the judges
you want to compare. For questions about multiple traits, groups or scoring
criteria, see the [model guide and its design requirements](docs/src/scope.md).

[Manual](docs/src/index.md) · [Release notes](NEWS.md) · [Help](docs/src/contributing.md) ·
[How to cite](CITATION.cff) · [MIT license](LICENSE)
