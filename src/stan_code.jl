# Unified access to the Stan program that pairs with `stan_data(x)`.

function _package_stan_program(name::AbstractString;
        directory::AbstractString = joinpath(dirname(@__FILE__), "stan"))
    source = joinpath(directory, name)
    isfile(source) || throw(ArgumentError("the package Stan program $(name) is not available"))
    contents = read(source, String)
    # Flatten only the package-owned includes so the returned program is self-contained.
    for include_name in ("mgmfrm_functions.stan", "correlated_2d_functions.stan")
        token = "#include $include_name\n"
        occursin(token, contents) || continue
        contents = replace(contents, token => read(joinpath(directory, include_name), String))
    end
    occursin("#include", contents) &&
        throw(ArgumentError("the package Stan program $(name) has an unresolved #include"))
    return contents
end

_no_stan_program(x, reason::AbstractString) = throw(ArgumentError(
    "stan_code has no Stan program for $(nameof(typeof(x))): $(reason)"))

"""
    stan_code(x) -> String

Return the Stan program that consumes [`stan_data(x)`](@ref stan_data) for the
same model, prior and design. Package-owned `#include` files are inlined, so the
result can be written to a `.stan` file and compiled with CmdStan.

Available for the one-dimensional MFRM `FacetSpec`/`FacetDesign`/`MFRMFit`,
standard MRCML targets (including populations), scale-identified GMFRM/MGMFRM
targets and fits, additive, explanatory, bounded, count and mixed-outcome
targets, scalar RW1 and static rater severity, shared-response joint ratings and the concurrent three-outcome
targets. For the reference-coded MFRM, the Stan program fixes the first item
and first rater at zero. Use the Julia backend for other hard anchors.

Exporting the program does not run Stan. Compare densities or posteriors before
treating a Stan run as a check of the Julia fit.

```julia
using BayesianMGMFRM, BayesianMGMFRM.GlassBox
target = mfrm_spec(ratings; person = :person, score = :score,
    facets = (item = :item, rater = :rater), prior = :default)
write("model.stan", stan_code(target))
write("data.json", BayesianMGMFRM.JSON3.write(stan_data(target)))
```
"""
stan_code(x) = _no_stan_program(x, "this object has no paired Stan program")

function stan_code(spec::FacetSpec)
    spec.family === :mfrm && !_is_mfrm_fixed_q(spec) && return stan_code(getdesign(spec))
    _no_stan_program(spec, "only the one-dimensional MFRM specification pairs with `stan_data(spec)`; " *
        "use `mfrm_spec(data; slope = ...)` or `mfrm_spec(data; q_matrix = ...)` for GMFRM or MGMFRM")
end
function stan_code(design::FacetDesign)
    _check_cmdstan_mfrm_design(design)
    return _package_stan_program("mfrm.stan")
end
stan_code(target::MFRMLogDensity) = stan_code(target.design)
stan_code(fit::MFRMFit) = stan_code(fit.design)

stan_code(t::ScaleIdentifiedMGMFRM.Target) = ScaleIdentifiedMGMFRM.stan_code(t)
stan_code(f::ScaleIdentifiedMGMFRM.Fit) = ScaleIdentifiedMGMFRM.stan_code(ScaleIdentifiedMGMFRM.checked(f))

stan_code(t::AdditiveFacets.MRCMLTarget) = AdditiveFacets.MRCML.stan_code(t)
stan_code(::AdditiveFacets.Target) = _package_stan_program("additive_facets.stan")
stan_code(t::AdditiveFacets.ExplanatoryTarget) = _package_stan_program(
    AdditiveFacets._owned_support(t) ? "explanatory_mixed_facets.stan" : "explanatory_facets.stan")
stan_code(::AdditiveFacets.BoundedTarget) = _package_stan_program("bounded_facets.stan")
stan_code(::AdditiveFacets.CountTarget) = _package_stan_program("count_facets.stan")
stan_code(::AdditiveFacets.MixedOutcomeTarget) = _package_stan_program("mixed_outcomes.stan")
stan_code(f::AdditiveFacets.Fit) = stan_code(getdesign(f))

stan_code(::Models.RaterDrift.M.Target) = _package_stan_program("rater_drift.stan")
stan_code(::Models.JointRatings.S.Target) = _package_stan_program("joint_rating_static.stan";
    directory = joinpath(dirname(@__FILE__), "joint_ratings", "stan"))
stan_code(::Models.ThreeIndicator.Concurrent.Target) = _package_stan_program("concurrent.stan")
stan_code(::Models.ThreeIndicator.Concurrent.AssociationTarget) = _package_stan_program("concurrent_ac.stan")
