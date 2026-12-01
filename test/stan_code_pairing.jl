module StanCodePairingChecks

using Test, Random
using BayesianMGMFRM
using BayesianMGMFRM.GlassBox
using BayesianMGMFRM.Legacy
using BayesianMGMFRM.Distributions: Normal, LogNormal, LKJ, Binomial

const B = BayesianMGMFRM

"Names declared in the `data { ... }` block of a Stan program."
function data_block_names(code::AbstractString)
    lines = split(code, '\n')
    start = findfirst(l -> occursin(r"^\s*data\s*\{", l), lines)
    start === nothing && return String[]
    depth = 0
    body = String[]
    for line in lines[start:end]
        clean = replace(line, r"//.*$" => "")
        depth += count(==('{'), clean) - count(==('}'), clean)
        push!(body, clean)
        depth <= 0 && break
    end
    names = String[]
    for statement in split(join(body[2:end-1], ' '), ';')
        s = replace(strip(statement), r"<[^<>]*>" => "")
        s = replace(s, r"=.*$" => "")
        m = match(r"([A-Za-z_][A-Za-z0-9_]*)\s*$", strip(s))
        m === nothing || push!(names, m.captures[1])
    end
    return names
end

data_keys(d) = Set(String.(collect(keys(d))))

include("fixtures/mixed_speaking.jl")
include("fixtures/concurrent_ratings.jl")

function checks()
    tbl = (person = repeat(["P1", "P2", "P3", "P4"], inner = 6), rater = repeat(["R1", "R2", "R3"], outer = 8),
        item = repeat(["I1", "I2"], inner = 3, outer = 4),
        perf = repeat(["PF1", "PF2", "PF3", "PF4", "PF5", "PF6", "PF7", "PF8"], inner = 3),
        score = [0, 1, 1, 1, 2, 1, 0, 0, 1, 1, 1, 2, 1, 2, 2, 2, 2, 1, 0, 1, 2, 1, 2, 2])
    base = (person = tbl.person, rater = tbl.rater, item = tbl.item, score = tbl.score)
    facets = (rater = :rater, item = :item)
    fd = FacetData(base; person = :person, rater = :rater, item = :item, score = :score, category_levels = [0, 1, 2])
    mfrm = mfrm_spec(fd)
    roster = (person = ["P1", "P2", "P3", "P4"], study = ["reference", "reference", "receiving", "receiving"])
    qtab = (person = repeat(["P$p" for p in 1:6], inner = 12), item = repeat(["I$i" for i in 1:4], inner = 3, outer = 6),
        rater = repeat(["R1", "R2", "R3"], outer = 24), score = [mod(p + i + r, 4) for p in 1:6 for i in 1:4 for r in 1:3])
    targets = Any[
        "MFRM FacetSpec" => mfrm,
        "MFRM FacetDesign" => getdesign(mfrm),
        "MRCML" => mfrm_spec(base; person = :person, score = :score, facets, steps = :global,
            category_levels = 0:2, prior = :default),
        "MRCML population" => mfrm_spec(base; person = :person, score = :score, facets, steps = :global,
            category_levels = 0:2, prior_sd = (facets = (rater = 0.6, item = 0.8), step = 0.6),
            population = (roster, person = :person, group = :study, reference = "reference",
                coefficient_prior = Normal(0.0, 1.0), sd_prior = LogNormal(0.0, 0.4))),
        "additive" => mfrm_spec(base; person = :person, score = :score, facets, steps = :global, category_levels = 0:2,
            prior_sd = (person = 1.0, facets = (rater = 1.0, item = 1.0), step = 1.0)),
        "explanatory" => mfrm_spec(tbl; person = :person, score = :score, facets = (rater = :rater, item = :item, perf = :perf),
            steps = :global, performance = :perf, category_levels = 0:2,
            prior_sd = (person = 1.0, facets = (rater = 1.0, item = 1.0), step = 1.0),
            population = (perf = LogNormal(-0.5, 0.5),)),
        "scale-identified MGMFRM" => mfrm_spec(qtab; person = :person, score = :score, facets = (item = :item, rater = :rater),
            steps = :item, category_levels = 0:3, prior = :default, q_matrix = Bool[1 0; 1 0; 0 1; 0 1], correlation = :lkj),
        "scale-identified GMFRM" => mfrm_spec(qtab; person = :person, score = :score, facets = (item = :item, rater = :rater),
            category_levels = 0:3, prior = :default, slope = :rater),
    ]
    cells = [(p, u, r) for p in 1:12 for u in 1:2 for r in 1:6 if mod(p + u + r, 3) != 0]
    population = (person = LogNormal(log(0.5), 0.35), recording = 0.3, assessor = LogNormal(log(0.4), 0.35))
    bounded = Dict{Symbol, Vector}(:speaker => [p for (p, u, r) in cells], :clip => [2p + u - 2 for (p, u, r) in cells],
        :judge => [r for (p, u, r) in cells], :score => [mod(13p + 7u + 17r, 101) * 1.0 for (p, u, r) in cells])
    bounded[:score][1:5] = [0.0, 100.0, 1e-8, 100 - 1e-8, 50.0]
    push!(targets, "bounded" => mfrm_spec(bounded; person = :speaker, score = :score,
        facets = (recording = :clip, assessor = :judge), performance = :clip,
        observation = (family = :zero_one_inflated_beta, bounds = (0.0, 100.0)),
        observation_prior = (precision = LogNormal(log(12), 0.4), endpoint_logit = Normal(-2, 0.7), upper_logit = Normal(0.3, 0.8)),
        population, intercept = Normal(0, 1.0)))
    trials = [(1, 5, 10, 20, 40)[mod1(2p + u, 5)] for (p, u, r) in cells]
    counts = Dict{Symbol, Vector}(:speaker => [p for (p, u, r) in cells], :clip => [2p + u - 2 for (p, u, r) in cells],
        :judge => [r for (p, u, r) in cells], :total => trials,
        :correct => [mod(13p + 7u + 17r, m + 1) for ((p, u, r), m) in zip(cells, trials)])
    for family in (:binomial, :beta_binomial)
        prior = family === :beta_binomial ? (; precision = LogNormal(log(8), 0.6)) : (;)
        push!(targets, "count $family" => mfrm_spec(counts; person = :speaker, score = :correct,
            facets = (recording = :clip, assessor = :judge), performance = :clip,
            observation = (; family, trials = :total), observation_prior = prior, population, intercept = Normal(0, 1.0)))
    end
    mixed = mixed_speaking_fixture()
    push!(targets, "mixed outcomes" => mfrm_spec(mixed; person = :speaker,
        facets = (recording = :clip, listener = :listener), performance = :clip,
        outcomes = (
            accent = (family = :zero_one_inflated_beta, score = :accent, bounds = (0.0, 100.0), direction = :higher_is_less,
                intercept = Normal(0.0, 1.5), precision = LogNormal(log(12.0), 0.45),
                endpoint_logit = Normal(-2.2, 0.9), upper_logit = Normal(0.0, 0.9)),
            comp = (family = :ordinal, score = :comp, categories = 1:5, step_sd = 1.0, intercept = Normal(0.0, 1.5)),
            intel = (family = :beta_binomial, score = :intel, trials = :words_total,
                intercept = Normal(0.8, 1.5), precision = LogNormal(log(18.0), 0.45))),
        population = (
            person = (dimensions = (:pronunciation, :intelligibility),
                sds = (pronunciation = LogNormal(log(0.8), 0.35), intelligibility = LogNormal(log(0.7), 0.35)),
                correlation = LKJ(2, 2.2),
                loadings = (accent = (1.0, 0.0), comp = (LogNormal(0.0, 0.35), Normal(0.2, 0.3)), intel = (0.0, 1.0))),
            recording = (sd = LogNormal(log(0.35), 0.35), loadings = (accent = 1.0, comp = LogNormal(0.0, 0.3), intel = 0.8)),
            listener = (dimensions = (:acc_sev, :comp_sev, :int_sev),
                sds = (acc_sev = LogNormal(log(0.45), 0.35), comp_sev = LogNormal(log(0.4), 0.35), int_sev = 0.35),
                correlation = LKJ(3, 1.8),
                loadings = (accent = (1.0, 0.0, 0.0), comp = (0.0, 1.0, 0.0), intel = (0.0, 0.0, 1.0))))))
    jr_rows = [(observation_id = "OBS_$(e)_$c", rating_event_id = "E$e", response_id = "O$o", person = "P$p",
        task = "T$t", rater = "R$r", criterion = c, score = mod(p + r + (c == "C2"), 3))
        for (e, (o, p, t, r)) in enumerate([(1,1,1,1),(2,2,2,2),(3,3,1,2),(4,4,2,1),(5,5,1,1),(6,6,2,2)]) for c in ("C1", "C2")]
    push!(targets, "joint ratings" => B.Models.JointRatings.S.Target(jr_rows;
        criteria = [(criterion = "C1", levels = 0:2, direction = :higher_is_more, threshold_group = "C1"),
            (criterion = "C2", levels = 0:2, direction = :higher_is_more, threshold_group = "C2")],
        prior = (task_sd = 1.0, rater_sd = (1.0, 1.0), step_sd = (1.0, 1.0), response_log_sd_mean = (-0.5, -0.5),
            response_log_sd_sd = (0.5, 0.5), beta_sd = (), person_lkj_eta = 2.0, response_lkj_eta = 2.0)))
    drift_rows = [(event_id="event-$b", performance="same-speech", rater="judge", time="block-$b", score=b-1)
                  for b in 1:2]
    grid = (; categories=2, time_ticks=[1, 2], time_labels=["block-1", "block-2"], time_unit="block")
    drift = B.Models.RaterDrift
    push!(targets, "RW1 severity" => drift.model(drift_rows; grid..., innovation_log_sd_mean=log(0.4)))
    push!(targets, "static severity" => drift.model(drift_rows; grid..., process=:static))
    C = B.Models.ThreeIndicator.Concurrent
    input = C.Input(concurrent_ratings_fixture(); source_sha256 = "a"^64)
    push!(targets, "concurrent" => getdesign(input; prior = :steps, interaction = :full))
    push!(targets, "concurrent association" => getdesign(input; prior = :steps, interaction = :full,
        association = :plackett, association_log_sd = 1.0))

    @testset "stan_code pairs with stan_data" begin
        for (label, x) in targets
            code = stan_code(x)
            declared = data_block_names(code)
            @test !isempty(declared)
            @test !occursin("#include", code)
            missing_names = setdiff(Set(declared), data_keys(stan_data(x)))
            isempty(missing_names) || @info "Stan data names missing from stan_data" label missing_names
            @test isempty(missing_names)
        end
        gmfrm_facet = mfrm_spec(fd; family = :gmfrm, discrimination = :rater)
        reference = mfrm_spec(fd; anchors = [(block=:rater, level="R1", value=0.0)])
        @test stan_code(reference) == stan_code(mfrm)
        @test stan_data(reference) == stan_data(mfrm)
        for (level, value) in (("R1", 0.5), ("R2", 0.0))
            anchored = mfrm_spec(fd; anchors = [(; block=:rater, level, value)])
            @test_throws ArgumentError stan_code(anchored)
            @test_throws ArgumentError stan_data(anchored)
        end
        @test_throws ArgumentError stan_code(gmfrm_facet)
        @test_throws ArgumentError stan_code(1.0)
        @test :stan_code in names(BayesianMGMFRM.GlassBox)
        @test !(:stan_code in names(BayesianMGMFRM))
    end
end

end

StanCodePairingChecks.checks()
