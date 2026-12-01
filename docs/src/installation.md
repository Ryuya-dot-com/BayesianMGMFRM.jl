# Installation

## Install from a local source tree

Use Julia 1.10.8 or newer. Extract the package archive and start Julia in the
directory containing its `Project.toml`. The following commands install the
accompanying source in a dedicated analysis project:

```julia
using Pkg
source_dir = pwd()
Pkg.activate("rating-analysis")
Pkg.develop(path=source_dir)
using BayesianMGMFRM
pkgdir(BayesianMGMFRM)   # the extracted package directory
pkgversion(BayesianMGMFRM)
```

Keep the extracted source directory, its archive or revision, and the
`rating-analysis/Project.toml` and `Manifest.toml` with your analysis.
For R, follow the quick start in the extracted
`interfaces/R/BayesianMGMFRM/README.md` to install the matching wrapper.

**Continue to [Your First Rating Analysis](first-analysis.md).** Its supplied
figures can also be read without installing or running Julia.

## Return to the same project

Start Julia in the extracted package directory and run:

```julia
using Pkg
Pkg.activate("rating-analysis")
using BayesianMGMFRM
```

Historical native fits require the original complete environment. See
[saved-result reproduction](api-saved-reporting.md#saved-result-reproduction).

## Optional plotting and other backends

The supplied figures need no plotting package. To draw new figures from your
own supported fit, run `Pkg.add("CairoMakie")` in your analysis project, then
`using CairoMakie`. The [figure recipe](examples.md#first-analysis-own-figures)
shows how to create the tutorial's selection from your own fit.
Turing is optional; install it only when choosing that
[fitting backend](fitting.md#Backends-and-Sampler-Controls).

The declared Julia minimum is not evidence of every platform/operation
combination. See the [recorded compatibility scope](api-saved-reporting.md#What-the-development-version-has-actually-verified)
when selecting an environment for an existing fit.
