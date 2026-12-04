# Installation

## Choose Julia on macOS

For a new analysis, use the official Julia distribution through Juliaup. Julia
1.13.4 is a tested version of the runtime for this package. The minimum
supported Julia version is 1.10.8.

1. If you already have Juliaup, go to step 2. Otherwise, run the official
   installer in Terminal, then open a new terminal window.

   ```sh
   curl -fsSL https://install.julialang.org | sh
   ```

2. Install the tested version, then check which executable starts.

   ```sh
   juliaup add 1.13.4
   julia +1.13.4 --startup-file=no -e 'println(VERSION); println(Sys.BINDIR)'
   ```

3. Start `julia +1.13.4` in your analysis directory to install through the
   registry. If you have a source archive, follow the local installation
   instructions below.

Homebrew provides two different installation routes. `brew install juliaup`
installs the version manager, which downloads the official Julia binaries.
`brew install julia` installs Homebrew’s own build, which links against
Homebrew libraries, including OpenSSL. If you have several installations,
`type -a julia` lists the launchers on your shell path. If the Homebrew Julia
binary appears first, the official installer's default launcher can be called
directly as `~/.juliaup/bin/julia +1.13.4`. See the
[Julia installation manual](https://docs.julialang.org/en/v1/manual/installation/)
and the [Homebrew Julia formula](https://github.com/Homebrew/homebrew-core/blob/main/Formula/j/julia.rb).

## Install version 0.2.0 from General

Once version 0.2.0 is available in the General registry, start Julia in your
analysis directory and enter:

```julia
using Pkg
Pkg.activate(".")
Pkg.add(PackageSpec(name="BayesianMGMFRM", version=v"0.2.0"))
using BayesianMGMFRM
pkgversion(BayesianMGMFRM)   # v"0.2.0"
```

Keep this directory's `Project.toml` and `Manifest.toml`. To return later,
start Julia in the same directory with `julia --project=.`.

## Install from a local source tree

Use Julia 1.10.8 or newer. On GitHub, open the revision you want and choose
**Code → Download ZIP**, or use the source archive supplied with your analysis.
Extract it and start Julia in the directory containing its `Project.toml`.
The following commands install the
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

## Return to the local-source project

Start Julia in the extracted package directory and run:

```julia
using Pkg
Pkg.activate("rating-analysis")
using BayesianMGMFRM
```

Historical native fits require the original complete environment. See
[saved-result reproduction](api-saved-reporting.md#saved-result-reproduction)
and the [versions tested for restoration](api-saved-reporting.md#What-the-development-version-has-actually-verified).

## Optional plotting and other backends

The supplied figures need no plotting package. To draw new figures from your
own supported fit, run `Pkg.add("CairoMakie")` in your analysis project, then
`using CairoMakie`. The [figure recipe](examples.md#first-analysis-own-figures)
shows how to create the tutorial's selection from your own fit.
The standard fit uses AdvancedHMC. To use the optional
[Turing backend](fitting.md#Backends-and-Sampler-Controls) for a scalar MFRM,
run the following in the same analysis project:

```julia
using Pkg
Pkg.add("Turing")
import Turing
Pkg.status(["Turing", "Libtask"]; mode=Pkg.PKGMODE_MANIFEST)
```

Pkg selects Libtask as a dependency of Turing. BayesianMGMFRM 0.2.0
supports the Turing 0.45 series. On Apple Silicon with official Julia
1.13.4, Turing 0.45.0 and Libtask 0.9.19 ran the package's scalar NUTS fit.
Keep your analysis manifest to reproduce its versions.

## If Julia reports an OpenSSL library loading error on macOS

A Homebrew Julia 1.12.5 installation failed to load `libcrypto` when
launched from R. If an error mentions `dlopen`, `libssl` or `libcrypto`,
run this in Terminal to see which Julia starts and which libraries it loads:

```sh
julia --startup-file=no -e 'println(VERSION, " ", Sys.BINDIR); using OpenSSL_jll, Libdl; println(Libdl.dlpath(OpenSSL_jll.libssl)); println(Libdl.dlpath(OpenSSL_jll.libcrypto))'
```

If this fails with the Homebrew build, follow the Juliaup steps above. Repeat
the command with `julia +1.13.4`. The official macOS binary loads both libraries
from its own installation. If the terminal check succeeds but R still fails,
start a fresh R session and pass the full path to that same executable as the
`julia` argument of `setup_mgmfrm()`. To print the exact path to copy, run:

```sh
julia +1.13.4 --startup-file=no -e 'println(joinpath(Sys.BINDIR, "julia"))'
```
