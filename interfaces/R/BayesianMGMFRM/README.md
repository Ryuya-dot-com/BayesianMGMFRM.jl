# BayesianMGMFRM for R

Use a data frame of ratings to estimate how much two judges differ in severity,
after accounting for the people and tasks they rated. R calls Julia to fit the
model. You can reopen a saved R fit and compare judges without starting Julia.

## Quick start

Install Julia 1.10.8 or newer. Extract the package archive and start R in
the directory containing its `Project.toml`. Install the dependencies once,
then install the wrapper and connect it to the Julia source in that directory:

```r
install.packages(c("JuliaConnectoR", "posterior", "jsonlite", "digest"))
install.packages("interfaces/R/BayesianMGMFRM", repos = NULL, type = "source")
library(BayesianMGMFRM)
setup_mgmfrm(project = file.path("rating-analysis", "r-bridge"), source_dir = ".")
```

If setup reports a missing `libcrypto` or `libssl` on macOS, see
[Select Julia for R on macOS](#select-julia-for-r-on-macos).

In the example data, each row records a `score` for one `person` on one `item`
from one `rater`. The possible scores are the integers 0 through 3.
The following call fits a one-dimensional Bayesian many-facet Rasch model:

```r
ratings <- read.csv(system.file("extdata", "ratings.csv", package = "BayesianMGMFRM"))
fit <- fit_mgmfrm(ratings, category_levels = 0:3, seed = 2026112401L)
diagnostics_mgmfrm(fit, "qualification")
contrast_mgmfrm(fit, facet = "rater", a = "R2", b = "R1", level = 0.90)
```

Check the diagnostics before interpreting the contrast. A positive difference
means R2 is stricter. If the credible interval extends to both sides of zero,
these ratings leave the direction uncertain. For your own data, supply the
possible score categories and map your column names with `person`, `item`,
`rater` and `score`. See `?fit_mgmfrm` for named facets and model options.

## Select Julia for R on macOS

RStudio and Terminal can find different Julia installations. A Homebrew Julia
1.12.5 build failed to load OpenSSL when started from R. With the official
Juliaup installation, run these commands in Terminal to get the executable
path for Julia 1.13.4. [Install Juliaup](https://julialang.org/install/)

```sh
juliaup add 1.13.4
julia +1.13.4 --startup-file=no -e 'println(joinpath(Sys.BINDIR, "julia"))'
```

Start a fresh R session in the extracted package directory. Replace the example
path below with the full path printed in Terminal. This example gives Julia
1.13 its own project. Use the same project when you return to the analysis.

```r
library(BayesianMGMFRM)
setup_mgmfrm(project = file.path("rating-analysis", "r-bridge-1.13"),
             source_dir = ".", julia = "/full/path/from/Terminal/julia")
```

## Return to the same analysis

Start R in the same directory, load `BayesianMGMFRM`, and repeat the
`setup_mgmfrm(..., source_dir = ".")` call above to fit more models.
If you installed the wrapper separately, `setup_mgmfrm()` selects Julia
engine revision `01a72e1a5b8f2f6ba483971c2a6547d368c3926d` in its own cache.

To reopen a saved result in a fresh R session:

```r
# Save after fitting
saveRDS(fit, "ratings-fit.rds")

# Reopen in a new session
library(BayesianMGMFRM)
restored <- readRDS("ratings-fit.rds")
contrast_mgmfrm(restored, facet = "rater", a = "R2", b = "R1", level = 0.90)
```

## Other rating questions

For a frequentist analysis of the teaching data, use
`fit_mgmfrm(ratings, 0:3, steps = "global", method = "mmle")`. Tasks I3
and I4 have no scores of 3. Sharing steps across tasks lets the model
estimate the upper step from tasks where that score occurs. For designs with
observed categories at each step owner, item-specific steps are also available.
To let judges or items differ in
how sharply they distinguish performances, use `model = "gmfrm"`. For several
traits, `model = "mgmfrm"` takes a Q matrix specifying which traits each item
measures. Both generalized models use Bayesian estimation.

<a id="common-plan-fair-average"></a>

- **Would the scores change if everyone faced the same judges and tasks?**
  Use `diagnostics_mgmfrm(fit, "fair_average", reference_plan = plan)` with
  known facet levels. This estimates expected scores on that plan. The
  uncertainty calculation depends on the estimator. See `?diagnostics_mgmfrm`
  for plan columns, shared effects and interval definitions.

- **Does judge severity vary between groups of speakers?** With columns
  named `Speaker`, `Score`, `Rater`, `Task` and `Group`, use the following
  one-dimensional model. `group` estimates population differences in ability.
  `Rater:Group` estimates each judge's additional severity difference relative
  to the panel. Facet role names follow the capitalization in the formula.

  ```r
  fit <- fit_mgmfrm(ratings, category_levels = 0:4, person = "Speaker",
                    score = "Score", facets = ~ Rater + Task + Rater:Group,
                    group = "Group", steps = "global")
  ```

  The equivalent named specification uses `facets = c("Rater", "Task")`,
  `group = "Group"` and `dff = "Rater"`. The default allows every judge to
  differ across groups. If the question concerns one prespecified judge and
  the other judges can serve as invariant references, use the same formula
  with `dff_mode = "split_rater", dff_focal = "R1"` (using that judge's ID).
  For a judge-by-task interaction, use `facets = ~ Rater * Task` and specify
  its `interaction_sd` in a Bayesian fit.

<a id="shared-personrater-or-persontestlet-effects-experimental"></a>
<a id="shared-personrater-or-persontestlet-effects"></a>

- **Did one judge give several scores to the same performance?** A shared
  event effect can model dependence across those scores. Specify an event ID
  that recurs for the same performance and judge. Consider its magnitude and
  uncertainty before interpreting it as a rating effect.
  [Shared effects and their assumptions](../../../docs/src/explanatory-ratings.md)

<a id="gaussian-g-theory-with-ml-or-reml"></a>

- **How would reliability change with a different panel?** With continuous
  scores, fit `model = "gtheory"` with `method = "reml"` or `"ml"`. Use
  `diagnostics_mgmfrm(gt, "reliability", counts = list(rater = 2:8))` for
  a fitted one-facet rater design. [Worked designs and R examples](../../../docs/src/multivariate-generalizability.md)

For a portable JSON copy, see `?handoff_mgmfrm` for export and
checksum verification.
