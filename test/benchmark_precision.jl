using Test
using BayesianMGMFRM.ValidationSuite: benchmark_result_row, benchmark_summary

@testset "Cross-engine benchmark evidence" begin
    julia_benchmark = benchmark_result_row(;
        benchmark = :minimal_pcm_nuts,
        engine = :advancedhmc,
        model = :mfrm_pcm,
        elapsed_seconds = (9.0, 10.0, 11.0),
        effective_sample_sizes = (900.0, 1000.0, 1100.0),
        time_to_quality_seconds = (8.0, 9.0, 10.0),
        time_to_quality_threshold_seconds = 15.0,
        idle_machine = true,
        hardware = :local_idle_machine,
        software = :julia_1)
    stan_benchmark = benchmark_result_row(;
        benchmark = :minimal_pcm_nuts,
        engine = :cmdstan,
        model = :stan_pcm,
        elapsed_seconds = (18.0, 20.0, 22.0),
        effective_sample_sizes = (720.0, 800.0, 880.0),
        time_to_quality_seconds = (16.0, 17.0, 18.0),
        time_to_quality_threshold_seconds = 30.0,
        idle_machine = true,
        hardware = :local_idle_machine,
        software = :cmdstan)
    @test julia_benchmark.schema == "bayesianmgmfrm.benchmark_result_row.v2"
    @test julia_benchmark.object === :benchmark_result_row
    @test julia_benchmark.engine === :julia
    @test julia_benchmark.reported_engine === :advancedhmc
    @test julia_benchmark.n_repetitions == 3
    @test julia_benchmark.elapsed_median_seconds ≈ 10.0
    @test julia_benchmark.ess_per_second_median ≈ 100.0
    @test julia_benchmark.time_to_quality_median_seconds ≈ 9.0
    @test julia_benchmark.time_to_quality_passed === true
    @test julia_benchmark.status === :passed
    @test stan_benchmark.engine === :stan
    @test stan_benchmark.ess_per_second_median ≈ 40.0
    benchmark_gate = benchmark_summary(julia_benchmark, stan_benchmark)
    @test benchmark_gate.schema == "bayesianmgmfrm.benchmark_summary.v2"
    @test benchmark_gate.passed
    @test benchmark_gate.status === :complete
    @test benchmark_gate.required_engines == (:julia, :stan)
    @test benchmark_gate.observed_engines == (:julia, :stan)
    @test benchmark_gate.n_rows == 2
    @test benchmark_gate.n_benchmarks == 1
    @test benchmark_gate.all_idle
    @test benchmark_gate.failed_time_to_quality == 0
    ratio_row = only(benchmark_gate.benchmark_rows)
    @test ratio_row.benchmark === :minimal_pcm_nuts
    @test ratio_row.status === :complete
    @test ratio_row.stan_to_julia_elapsed_ratio ≈ 2.0
    @test ratio_row.julia_to_stan_ess_per_second_ratio ≈ 2.5
    @test isequal(
        benchmark_gate,
        benchmark_summary(julia_benchmark, stan_benchmark; view = :full),
    )
    public_benchmark_gate = benchmark_summary(
        julia_benchmark,
        stan_benchmark;
        view = :public,
    )
    @test public_benchmark_gate.schema ==
        "bayesianmgmfrm.benchmark_summary_public.v2"
    @test :next_gate ∉ keys(public_benchmark_gate)
    missing_engine_gate = benchmark_summary([julia_benchmark])
    @test !missing_engine_gate.passed
    @test missing_engine_gate.status === :incomplete
    @test missing_engine_gate.missing_required_engines == (:stan,)
    custom_engine_gate = benchmark_summary(
        julia_benchmark;
        required_engines = (:advancedhmc,),
        min_repetitions = 3)
    @test custom_engine_gate.passed
    @test custom_engine_gate.required_engines == (:julia,)
    too_few_repeats = benchmark_summary(
        julia_benchmark,
        stan_benchmark;
        min_repetitions = 4)
    @test !too_few_repeats.passed
    @test too_few_repeats.rows_with_few_repetitions == 2
    failed_benchmark = benchmark_result_row(;
        benchmark = :minimal_pcm_nuts,
        engine = :advancedhmc,
        model = :mfrm_pcm,
        elapsed_seconds = (9.0, 10.0, 11.0),
        time_to_quality_seconds = (8.0, 9.0, 10.0),
        time_to_quality_threshold_seconds = 8.0)
    @test failed_benchmark.status === :failed
    failed_benchmark_gate = benchmark_summary(failed_benchmark, stan_benchmark)
    @test !failed_benchmark_gate.passed
    @test failed_benchmark_gate.failed_time_to_quality == 1
    @test_throws ArgumentError benchmark_result_row(;
        benchmark = :minimal_pcm_nuts,
        engine = :advancedhmc,
        model = :mfrm_pcm,
        elapsed_seconds = ())
    @test_throws ArgumentError benchmark_result_row(;
        benchmark = :minimal_pcm_nuts,
        engine = :advancedhmc,
        model = :mfrm_pcm,
        elapsed_seconds = (1.0, 2.0),
        effective_sample_sizes = (100.0,))
    @test_throws ArgumentError benchmark_result_row(;
        benchmark = :minimal_pcm_nuts,
        engine = :advancedhmc,
        model = :mfrm_pcm,
        elapsed_seconds = (1.0, 2.0),
        time_to_quality_seconds = (1.0,))
    @test_throws ArgumentError benchmark_summary(NamedTuple[])
    @test_throws ArgumentError benchmark_summary(Any[1])
    @test_throws ArgumentError benchmark_summary(julia_benchmark; min_repetitions = 0)
    @test_throws ArgumentError benchmark_summary(
        julia_benchmark;
        view = :unknown,
    )
end

@testset "Precision evidence for each repetition" begin
    settings = (; benchmark=:judge_contrast, model=:pcm, elapsed_seconds=(10, 20, 40))
    row(engine; kwargs...) = benchmark_result_row(; settings..., engine, kwargs...)
    timed = row(:cmdstan; time_to_quality_seconds=(5, 10, 25),
        bulk_ess=(480, 900, 1600), tail_ess=(250, 520, 1200))
    elapsed_only = row(:julia; time_to_quality_threshold_seconds=100)
    @test ismissing(elapsed_only.time_to_quality_median_seconds)
    @test ismissing(elapsed_only.time_to_quality_passed)
    @test timed.quality_reached == (true, true, true)
    @test benchmark_summary(timed; required_engines=:stan).passed
    @test benchmark_summary(elapsed_only, timed).status === :incomplete
    @test !benchmark_summary(row(:julia), row(:cmdstan); view=:public).passed

    mixed = row(:julia; quality_reached=(true, false, missing),
        time_to_quality_seconds=(5, missing, missing),
        bulk_ess=(500, 1000, 2000), tail_ess=(250, 400, missing))
    summary = benchmark_summary(mixed, timed)
    engines = only(summary.benchmark_rows)
    @test summary.quality_counts == engines.quality_counts ==
        (; reached=4, unreached=1, unmeasured=1, timed=4)
    @test !summary.passed
    @test summary.failed_time_to_quality == 1
    @test ismissing(engines.julia_time_to_quality_median_seconds)
    @test engines.stan_time_to_quality_median_seconds == 10.0
    @test ismissing(mixed.time_to_quality_iqr_seconds)
    @test engines.julia_bulk_ess_per_second_median == 50.0
    @test ismissing(engines.julia_tail_ess_per_second_median)
    @test isequal(mixed.tail_ess_per_second, (25.0, 20.0, missing))
    @test engines.stan_bulk_ess_per_second_median == 45.0
    @test engines.stan_tail_ess_per_second_median == 26.0

    final_only = row(:julia; quality_reached=(true, true, true))
    final_summary = benchmark_summary(final_only, timed)
    @test final_summary.quality_counts == (; reached=6, unreached=0, unmeasured=0, timed=3)
    @test !final_summary.passed
    @test final_summary.failed_time_to_quality == 0
    different_target = row(:julia; time_to_quality_seconds=(5, 5, 5), target_quality=:mean_only)
    @test !benchmark_summary(different_target, timed).passed

    # A v1 row could pass a time budget solely because elapsed time was copied.
    legacy = (; schema="bayesianmgmfrm.benchmark_result_row.v1", benchmark=:judge_contrast,
        model=:pcm, engine=:julia, n_repetitions=3, idle_machine=true,
        elapsed_median_seconds=20.0, elapsed_iqr_seconds=15.0, ess_per_second_median=50.0,
        time_to_quality_median_seconds=20.0, time_to_quality_passed=true, status=:passed)
    old_summary = benchmark_summary(legacy, timed)
    old_engines = only(old_summary.benchmark_rows)
    @test !old_summary.passed
    @test old_summary.quality_counts == (; reached=3, unreached=0, unmeasured=3, timed=3)
    @test old_engines.julia_elapsed_median_seconds == 20.0
    @test old_engines.julia_ess_per_second_median == 50.0
    @test ismissing(old_engines.julia_time_to_quality_median_seconds)

    @test_throws ArgumentError row(:julia; quality_reached=(true, true))
    @test_throws ArgumentError row(:julia; quality_reached=(true, true, 1))
    @test_throws ArgumentError row(:julia; quality_reached=(true, false, true),
        time_to_quality_seconds=(5, 5, 5))
    @test_throws ArgumentError row(:julia; time_to_quality_seconds=(11, 5, 5))
    @test_throws ArgumentError row(:julia; time_to_quality_seconds=(Inf, 5, 5))
    @test_throws ArgumentError row(:julia; tail_ess=(2.0, -1.0, 4.0))
    @test_throws ArgumentError benchmark_summary(merge(timed, (; quality_reached=(false,true,true))))
end
