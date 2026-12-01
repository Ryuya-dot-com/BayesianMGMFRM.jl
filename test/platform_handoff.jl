using BayesianMGMFRM
using SHA

include(joinpath(@__DIR__, "..", "examples", "first_analysis_v02.jl"))
prepared = FirstMFRMAnalysisV02.inputs()
# Exercise persistence even when short chains leave the fit unqualified.
controls = merge(prepared.controls, (; chains = 2, warmup = 40, ndraws = 40))
fitted = fit(prepared.spec; controls...)
result = contrast(fitted; facet = :rater, left = "R2", right = "R1", interval = 0.90)
portable = BayesianMGMFRM.PortableHandoff
directory = only(ARGS)
path = joinpath(directory, "platform-handoff.json")
portable.save_handoff(path, portable.export_handoff(fitted))
expected = (; sha256 = bytes2hex(open(sha256, path)), qualified = qualify(fitted).qualified,
              estimate = result.mean, lower = result.lower, upper = result.upper)
write(joinpath(directory, "platform-contrast.json"), BayesianMGMFRM.JSON3.write(expected))
