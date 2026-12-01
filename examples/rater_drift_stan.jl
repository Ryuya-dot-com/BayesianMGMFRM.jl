# From the package root:
# julia --project=. examples/rater_drift_stan.jl NEW_DIRECTORY
using BayesianMGMFRM
using BayesianMGMFRM.GlassBox: stan_code, stan_data, parameter_names

function speech_blocks()
    # Each matrix is one judge. Rows are equally spaced scoring blocks.
    # Columns are the same four recordings in every block. These scores are illustrative.
    blocks = ["start", "middle", "before_audio", "after_audio", "later"]
    scores = ([0 1 1 2; 0 1 2 2; 1 2 2 3; 0 0 1 2; 0 1 1 2],
              [0 0 1 2; 0 1 2 2; 1 1 2 3; 0 1 1 2; 0 1 2 2])
    rows = [(event_id="r$r-b$b-s$p", performance="speech-$p", rater="judge-$r",
             time=blocks[b], score=scores[r][b,p])
            for r in eachindex(scores) for b in eachindex(blocks) for p in axes(scores[r], 2)]
    drift = BayesianMGMFRM.Models.RaterDrift
    # Uto (2023, Table 7) selected -2 for daily essay ratings. Here a time step is one block.
    model = drift.model(rows; categories=4, time_ticks=collect(eachindex(blocks)),
        time_labels=blocks, time_unit="scoring block", innovation_log_sd_mean=-2.0)
    design = drift.design_review(model; reference="before_audio")
    after = only(findall(==("after_audio"), design.time_labels))
    all(==("linked"), design.status[:, after]) || error("Unlinked pre/post contrast")
    return (; model, design)
end

function fit_speech_blocks(directory)
    model, design = speech_blocks()
    # Stan uses numeric indices. Keep the judge and block labels with each draw column.
    severity_columns = ["severity.$r.$b" for r in eachindex(design.rater_labels)
                        for b in eachindex(design.time_labels)]
    labels = Dict("severity.$r.$b" => "$judge/$block" for (r, judge) in enumerate(design.rater_labels)
                  for (b, block) in enumerate(design.time_labels))
    raw_columns = ["q.$i" for i in eachindex(parameter_names(model))]
    roles = (; parameters=(; raw=raw_columns, severity=severity_columns), labels)
    fitted = BayesianMGMFRM.StanAdapter.fit_stan(stan_code(model), stan_data(model);
        roles, chains=4, warmup=1000, ndraws=1000, seed=4525, target_accept=0.95,
        max_depth=12, work_dir=directory,
        metadata=(; example="Artificial speech ratings", reference=design.reference,
                   judges=design.rater_labels, blocks=design.time_labels))
    save_fit(joinpath(directory, "speech.jls"), fitted)
    return fitted
end

function summarize_speech_blocks(fitted)
    println("Sampler and parameter diagnostics passed: ", qualify(fitted).qualified)
    for judge in ("judge-1", "judge-2")
        # contrast subtracts the two states within each retained draw.
        change = contrast(fitted; left="$judge/after_audio", right="$judge/before_audio",
                          interval=0.95).result
        quantiles = change.precision.quantiles
        println(judge, "  after minus before: ", change.mean,
            "  95% interval [", change.lower, ", ", change.upper, "]",
            "  MCSE (mean, lower, upper) ",
            (change.precision.mean_mcse, first(quantiles).mcse, last(quantiles).mcse))
    end
end

if abspath(PROGRAM_FILE) == @__FILE__
    if length(ARGS) != 1 || ARGS == ["--help"]
        println("Usage: julia --project=. examples/rater_drift_stan.jl NEW_DIRECTORY")
        exit(isempty(ARGS) || ARGS == ["--help"] ? 0 : 1)
    end
    summarize_speech_blocks(fit_speech_blocks(only(ARGS)))
end
