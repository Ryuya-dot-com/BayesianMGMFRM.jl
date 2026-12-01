# Standalone check and part of the generalized test group.
isdefined(@__MODULE__, :MFRMCorrelated2DChecks) || include("mfrm_correlated_2d.jl")
module SamplingObserverChecks
using Test, Random, Logging, LinearAlgebra, BayesianMGMFRM
using BayesianMGMFRM.GlassBox
using ..MFRMCorrelated2DChecks: specification, PRIOR
const B = BayesianMGMFRM

@testset "Initial dense inverse mass in sampler coordinates" begin
    target = B._MFRMFixedQCorrelated2DLogDensity(specification(); prior=PRIOR)
    initial = initial_params(target)
    n = length(initial)
    identity_mass = Matrix{Float64}(I, n, n)
    run(; kwargs...) = B._run_generalized_candidate_advancedhmc(target, initial;
        metric=:dense, ndraws=8, warmup=0, chains=2, max_depth=3, seed=723, kwargs...)
    plain = run()
    explicit = run(; _initial_inverse_mass=identity_mass)
    @test plain.draws == explicit.draws
    @test plain.sampler_stats == explicit.sampler_stats
    @test !hasproperty(plain.controls, :initial_inverse_mass)

    supplied = copy(identity_mass)
    supplied[1,2] = supplied[2,1] = 0.3
    events = NamedTuple[]
    tuned = run(; _initial_inverse_mass=supplied, _sampling_observer=e -> push!(events, e))
    @test all(e -> e.metric.M⁻¹ == supplied, filter(e -> e.phase === :sampling_start, events))
    @test all(e -> e.stat.mass_matrix.M⁻¹ == supplied, filter(e -> e.phase === :transition, events))
    @test tuned.draws != plain.draws
    @test tuned.controls.initial_inverse_mass == supplied
    @test isnothing(B._check_generalized_sample_run(target, tuned))
    invalid = merge(tuned.controls, (; initial_inverse_mass=zeros(2,2)))
    @test_throws ArgumentError B._check_generalized_sample_run(target, merge(tuned, (; controls=invalid)))
    @test occursin("supplied metric", only(tuned.controls.adaptation_plan.warnings))
    snapshots = Matrix{Float64}[]
    observer = function(e)
        if e.phase === :transition && e.stat.iterations in (1, 201)
            push!(snapshots, copy(e.stat.mass_matrix.M⁻¹))
        end
    end
    B._run_generalized_candidate_advancedhmc(target, initial; metric=:dense, ndraws=2,
        warmup=200, chains=1, max_depth=3, seed=723, _initial_inverse_mass=supplied,
        _sampling_observer=observer)
    @test length(snapshots) == 2 && first(snapshots) == supplied
    learned = last(snapshots)
    # Online covariance can differ by rounding between its two triangles.
    @test learned ≈ learned'
    @test isposdef(Symmetric(learned)) && learned != supplied
    supplied[1,1] = 3.0
    @test tuned.controls.initial_inverse_mass[1,1] == 1.0
    @test_throws ArgumentError B._advancedhmc_metric(:diagonal, 2, [1.0 0; 0 1])
    @test_throws ArgumentError B._advancedhmc_metric(:dense, 2, [1.0 .2; 0 1])
    @test_throws ArgumentError B._advancedhmc_metric(:dense, 3, [1.0 0; 0 1])
    @test_throws PosDefException B._advancedhmc_metric(:dense, 2, [1.0 0; 0 -1])
end

@testset "private sampling observer preserves trajectories" begin
    target = B._MFRMFixedQCorrelated2DLogDensity(specification(); prior=PRIOR)
    initial = initial_params(target)
    for metric in (:diagonal, :dense), warmup in (0, 120), record_warmup in (false, true)
        options = (; metric, warmup, record_warmup, chains=2, ndraws=8,
            max_depth=3, init_jitter=0.1, progress=false)
        plain_rng, observed_rng = MersenneTwister(918), MersenneTwister(918)
        events = NamedTuple[]
        observer = event -> push!(events, event.phase === :transition ?
            (; event.phase, event.chain, iteration=event.stat.iterations,
                is_adapt=event.stat.is_adapt, n_steps=event.stat.n_steps) : event)
        plain, observed = with_logger(NullLogger()) do
            (B._run_generalized_candidate_advancedhmc(target, initial; rng=plain_rng, options...),
             B._run_generalized_candidate_advancedhmc(target, initial; rng=observed_rng,
                options..., _sampling_observer=observer))
        end
        @test isequal(plain, observed)
        @test rand(plain_rng, 10) == rand(observed_rng, 10)
        @test length(events) == 2 * (warmup + 8 + 2)
        for chain in 1:2
            chain_events = filter(e -> e.chain == chain, events)
            @test first(chain_events).phase === :sampling_start
            @test last(chain_events).phase === :sampling_end
            transitions = chain_events[2:end-1]
            @test getproperty.(transitions, :iteration) == 1:(warmup+8)
            @test getproperty.(transitions, :is_adapt) == [trues(warmup); falses(8)]
            retained = filter(r -> r.chain == chain, observed.sampler_stats)
            @test getproperty.(transitions[warmup+1:end], :n_steps) == getproperty.(retained, :n_steps)
        end
    end
    @test_throws ArgumentError B._run_generalized_candidate_advancedhmc(target, initial;
        _sampling_observer=:invalid)
    @test_throws B._SamplerError B._run_generalized_candidate_advancedhmc(target, initial;
        chains=1, warmup=0, ndraws=8, _sampling_observer=event -> error("observer failed"))

    # The same hook reaches the runner through the actual public fitting path.
    model = B.Models.correlated(specification())
    options = (; prior=PRIOR, chains=1, warmup=0, ndraws=8, max_depth=3, seed=918)
    events = Symbol[]
    plain = B.Models.fit(model; options...)
    observed = B.Models.fit(model; options...,
        _sampling_observer=event -> push!(events, event.phase))
    @test isequal(plain.record.run, observed.record.run)
    @test plain.record.content_hash == observed.record.content_hash
    @test events == [:sampling_start; fill(:transition, 8); :sampling_end]
end
end
