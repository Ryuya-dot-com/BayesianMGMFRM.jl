using BayesianMGMFRM, Serialization, Test, TOML, SHA
using BayesianMGMFRM.Legacy
include("../examples/saved_prediction_workflow.jl")
# Separate processes can differ by a few ulps in floating-point reductions.
# Keep IDs, labels, shapes, missing values, and integer counts exact.
replay_equal(a, b) = isequal(a, b)
replay_equal(a::Float64, b::Float64) = isequal(a, b) || isapprox(a, b; rtol=8eps(Float64), atol=0)
replay_equal(a::NamedTuple, b::NamedTuple) = keys(a) == keys(b) && replay_equal(values(a), values(b))
replay_equal(a::Tuple, b::Tuple) = length(a) == length(b) && all(replay_equal(x,y) for (x,y) in zip(a,b))
replay_equal(a::AbstractArray, b::AbstractArray) = axes(a) == axes(b) && all(replay_equal(x,y) for (x,y) in zip(a,b))
replay_equal(a::AbstractDict, b::AbstractDict) = keys(a) == keys(b) && all(replay_equal(v,b[k]) for (k,v) in a)

input,output=ARGS
config=TOML.parsefile(joinpath(input,"inputs.toml"))
paths=[name=>joinpath(input,file) for (name,file) in zip(config["names"],config["files"])]
before=[sha256(read(path)) for (_,path) in paths]
expected=deserialize(joinpath(input,"expected.jls"))
actual=saved_prediction_workflow(paths...;directory=output,
    dataset_id=config["dataset_id"],observation_ids=config["observation_ids"],comparison_axis=:model)
checks=@testset "Fresh-session public saved prediction workflow" begin
    @test isequal(actual.comparison,expected.comparison)
    @test [r.model for r in actual.models]==[r.model for r in expected.models]
    for (a,b) in zip(actual.models,expected.models)
        @test isequal(a.diagnostics,b.diagnostics)
        @test replay_equal(a.parameter_mcse,b.parameter_mcse)
        @test replay_equal(a.report["waic"],b.report["waic"])
        @test replay_equal(a.report["loo"],b.report["loo"])
        @test a.report["diagnostics"]==b.report["diagnostics"]
    end
    @test before==[sha256(read(path)) for (_,path) in paths]
end
open(joinpath(output,"replay.toml"),"w") do io
    counts=Test.get_test_counts(checks)
    TOML.print(io,Dict("status"=>"passed","assertions"=>(counts isa Tuple ? counts[1]+counts[5] : counts.passes+counts.cumulative_passes),
        "julia_version"=>string(VERSION),"pid"=>getpid(),"new_posterior_fits"=>0))
end
