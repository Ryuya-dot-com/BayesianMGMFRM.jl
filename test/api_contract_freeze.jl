using Test
using BayesianMGMFRM
using BayesianMGMFRM.GlassBox
using BayesianMGMFRM.Legacy
using BayesianMGMFRM.Distributions: Normal, LogNormal
import BayesianMGMFRM.ForwardDiff as ForwardDiff
using LinearAlgebra

module ContractReportingFixture
using BayesianMGMFRM
using BayesianMGMFRM.GlassBox
using BayesianMGMFRM.Legacy
const B = BayesianMGMFRM
include("fixtures/reporting_fit.jl")
end

@testset "Layer-1 & Layer-2 model × operation contract freeze (CR2 / v0.2)" begin
    # 1. Slimmed v0.2 root export contract, submodules & ModelOperationMatrix
    rc = BayesianMGMFRM._root_api_contract()
    @test rc.schema == "bayesianmgmfrm.root_api_contract.v2"
    @test rc.release_line == "0.2.x"
    @test length(rc.layer1_practitioner) == 41
    @test setdiff(Set(names(BayesianMGMFRM; all = false, imported = false)), Set([:BayesianMGMFRM])) ==
        Set(rc.layer1_practitioner)
    for nonroot in (:GlassBox, :ValidationSuite, :Legacy, :Models, :MRCML,
                    :StanAdapter, :PortableHandoff, :ModelOperationMatrix)
        @test nonroot ∉ names(BayesianMGMFRM)
        @test isdefined(BayesianMGMFRM, nonroot)
    end
    @test setdiff(Set(names(BayesianMGMFRM.GlassBox)), Set([:GlassBox])) == Set(rc.glass_box)
    @test setdiff(Set(names(BayesianMGMFRM.ValidationSuite)), Set([:ValidationSuite])) == Set(rc.validation_suite)
    @test setdiff(Set(names(BayesianMGMFRM.Legacy)), Set([:Legacy])) == Set(rc.legacy)
    @test isempty(intersect(Set(rc.layer1_practitioner), Set(rc.glass_box)))
    @test isempty(intersect(Set(rc.layer1_practitioner), Set(rc.validation_suite)))
    @test isempty(intersect(Set(rc.layer1_practitioner), Set(rc.legacy)))
    @test !BayesianMGMFRM.ValidationSuite.contract().root_compatibility_preserved
    @test BayesianMGMFRM.ValidationSuite.contract().release_line == "0.2.x"

    mat = BayesianMGMFRM.ModelOperationMatrix.audit()
    @test mat.schema == "bayesianmgmfrm.model_operation_matrix.v1"
    @test mat.n_routes == length(unique(r.route for r in mat.rows)) == 27
    @test only(r for r in mat.rows if r.route == :scalar_gmfrm).tier == :supported
    @test only(r for r in mat.rows if r.route == :scale_identified_mgmfrm).tier == :domain_scoped
    @test only(r for r in mat.rows if r.route == :explicit_prior_mgmfrm).tier == :domain_scoped
    @test only(r for r in mat.rows if r.route == :correlated_3d).tier == :domain_scoped
    @test only(r for r in mat.rows if r.route == :joint_ratings).operation_tiers.within_criterion_contrast == :domain_scoped
    @test only(r for r in mat.rows if r.route == :ordinal_association).operation_tiers.event_log_odds_ratio == :domain_scoped
    @test only(r for r in mat.rows if r.route == :scale_identified_mgmfrm).layer2 == :all_supported
    @test only(r for r in mat.rows if r.route == :scalar_mrcml_design).layer2 == :scalar_category_design_tam_and_stan
    @test only(r for r in mat.rows if r.route == :scalar_mrcml_linked_mmle_contrast).tier == :supported
    for route in (:scalar_mrcml_gaussian_calibration_transfer,:scalar_mrcml_plausible_values,
                  :scalar_mrcml_subset_mean_equating)
        @test only(r for r in mat.rows if r.route == route).tier === :supported
    end
    @test all(r.tier == :experimental for r in mat.rows if r.route in (:scalar_mrcml_equating,:scalar_mrcml_population))
    @test only(r for r in mat.rows if r.route == :scalar_mrcml_equating).layer2 == :anchor_constraints_and_covariance
    @test only(r for r in mat.rows if r.route == :scalar_mrcml_population).inference == :grouped_nuts_or_mmle

    # 2. Common 1D MFRM + AdditiveFacets finite & explanatory Layer-1/Layer-2 alignment
    tbl = (
        person = repeat(["P1", "P2", "P3", "P4"], inner = 6),
        rater = repeat(["R1", "R2", "R3"], outer = 8),
        item = repeat(["I1", "I2"], inner = 3, outer = 4),
        perf = repeat(["PF1", "PF2", "PF3", "PF4", "PF5", "PF6", "PF7", "PF8"], inner = 3),
        score = [0, 1, 1, 1, 2, 1, 0, 0, 1, 1, 1, 2, 1, 2, 2, 2, 2, 1, 0, 1, 2, 1, 2, 2],
    )
    fd = FacetData((person = tbl.person, rater = tbl.rater, item = tbl.item, score = tbl.score);
        person = :person, rater = :rater, item = :item, score = :score, category_levels = [0, 1, 2])
    mf = ContractReportingFixture.reporting_fit(:mfrm; data=fd, thresholds=mfrm_spec(fd).thresholds)
    q_mf = initial_params(mf.design) .+ 0.15
    value, gradient = logdensity_and_gradient(mf, q_mf)
    @test value ≈ logposterior(mf, q_mf)
    for j in eachindex(q_mf)
        step = zeros(length(q_mf))
        step[j] = 1e-5
        numerical = (logposterior(mf, q_mf + step) - logposterior(mf, q_mf - step)) / (2e-5)
        @test gradient[j] ≈ numerical atol=1e-7
    end
    @test validate_design(mf).passed == true
    @test design_summary(mf).n_observations == 24
    @test logprior(mf, q_mf) + loglikelihood(mf, q_mf) ≈ logposterior(mf, q_mf) atol = 1e-12
    @test sum(pointwise_loglikelihood(mf, q_mf)) ≈ loglikelihood(mf, q_mf) atol = 1e-12
    @test stan_data(mf) isa Union{AbstractDict, NamedTuple}

    # Finite-panel AdditiveFacets.Target & Fit
    af_t = mfrm_spec((person = tbl.person, rater = tbl.rater, item = tbl.item, score = tbl.score);
        person = :person, score = :score, facets = (rater = :rater, item = :item), steps = :global, category_levels = 0:2,
        prior_sd = (person = 1.0, facets = (rater = 1.0, item = 1.0), step = 1.0))
    q_af = initial_params(af_t)
    @test length(q_af) == length(parameter_names(af_t; scale = :raw))
    @test logprior(af_t, q_af) + loglikelihood(af_t, q_af) ≈ logposterior(af_t, q_af) atol = 1e-12

    af_fit = fit(af_t; chains = 2, warmup = 25, ndraws = 25, seed = 102)
    @test logposterior(af_fit, q_af) ≈ logposterior(af_t, q_af) atol = 1e-12
    @test stan_data(af_fit) isa AbstractDict
    @test isfinite(waic(af_fit).elpd_waic)
    @test isfinite(psis_loo(af_fit).elpd_loo)
    @test criteria(af_fit).psis_loo.elpd_loo ≈ psis_loo(af_fit).elpd_loo atol = 1e-12
    @test facet_summary(af_fit; facet = :rater).n_levels == 3
    @test category_summary(af_fit).schema == "bayesianmgmfrm.additive_category_summary.v1"
    @test ranking(af_fit; facet = :person, top_k = 2).n_levels == 4
    @test 0.0 <= reliability(af_fit; facet = :person).reliability <= 1.0
    @test classification(af_fit; cutoff = 0.0).cohort.n_people == 4
    @test event_probabilities(af_fit; rows = [1, 2]).schema == BayesianMGMFRM.AdditiveFacets.PREDICTION_SCHEMA

    # ExplanatoryTarget refuses bare waic/psis_loo with unit=:performance guidance
    ex_t = mfrm_spec(tbl; person = :person, score = :score,
        facets = (rater = :rater, item = :item, perf = :perf), steps = :global,
        performance = :perf, category_levels = 0:2,
        prior_sd = (person = 1.0, facets = (rater = 1.0, item = 1.0), step = 1.0),
        population = (perf = LogNormal(-0.5, 0.5),))
    ex_fit = fit(ex_t; chains = 2, warmup = 20, ndraws = 20, seed = 103)
    @test_throws ArgumentError waic(ex_fit)
    @test_throws ArgumentError psis_loo(ex_fit)
    @test isfinite(criteria(ex_fit; unit = :performance, integrate = :perf).elpd)

    # 3. Explicit paradigm required on mfrm_spec + MRCMLTarget `:nuts`/`:mmle`/`:jmle` orthogonality + Layer-1 group `contrast`
    @test_throws ArgumentError mfrm_spec((person = tbl.person, rater = tbl.rater, item = tbl.item, score = tbl.score);
        person = :person, score = :score, facets = (rater = :rater, item = :item), steps = :global, category_levels = 0:2)
    @test_throws ArgumentError mfrm_spec((person = tbl.person, rater = tbl.rater, item = tbl.item, score = tbl.score);
        person = :person, score = :score, facets = (rater = :rater, item = :item), steps = :global,
        interactions = ((:rater, :item),), category_levels = 0:2)
    @test_throws ArgumentError mfrm_spec((person = tbl.person, rater = tbl.rater, item = tbl.item, score = tbl.score);
        person = :person, score = :score, facets = (rater = :rater, item = :item), steps = :global, category_levels = 0:2,
        prior = :none, prior_sd = (person = 1.0, facets = (rater = 1.0, item = 1.0), step = 1.0))

    freq_spec = mfrm_spec((person = tbl.person, rater = tbl.rater, item = tbl.item, score = tbl.score);
        person = :person, score = :score, facets = (rater = :rater, item = :item), steps = :global, category_levels = 0:2,
        prior = :none)
    @test_throws ArgumentError stan_data(freq_spec)
    freq_fit = fit(freq_spec; method = :jmle)
    for fn in (posterior_summary, posterior_mcse, waic, psis_loo, ranking,
               predictive_check, sampler_controls, stan_data, logprior, logposterior)
        @test_throws ArgumentError fn(freq_fit)
    end
    @test_throws ArgumentError classification(freq_fit; cutoff = 0.0)
    @test_throws ArgumentError prior_sensitivity(freq_fit, :alt)

    # MRCMLTarget `:nuts`/`:mmle`/`:jmle` orthogonality & grouped Layer-1 `contrast(pv/fit; group, reference)`
    mr_noprior = mfrm_spec((person = tbl.person, rater = tbl.rater, item = tbl.item, score = tbl.score);
        person = :person, score = :score, facets = (rater = :rater, item = :item), steps = :global,
        interactions = ((:rater, :item),), category_levels = 0:2, prior = :none)
    mr_target = mfrm_spec((person = tbl.person, rater = tbl.rater, item = tbl.item, score = tbl.score);
        person = :person, score = :score, facets = (rater = :rater, item = :item), steps = :global,
        interactions = ((:rater, :item),), category_levels = 0:2,
        prior_sd = (person = 1.0, facets = (rater = 0.7, item = 0.7), step = 0.6, interactions = (rater_item = 0.4,)))
    mr_mmle_np = fit(mr_noprior; method = :mmle)
    mr_mmle_tg = fit(mr_target; method = :mmle)
    mr_jmle_np = fit(mr_noprior; method = :jmle, extreme_adjustment = 0.3)
    mr_jmle_tg = fit(mr_target; method = :jmle, extreme_adjustment = 0.3)
    mr_nuts_tg = fit(mr_target; method = :nuts, chains = 2, warmup = 15, ndraws = 15, seed = 202)
    @test abs(loglikelihood(mr_mmle_tg) - loglikelihood(mr_mmle_np)) <= 1e-12
    @test abs(loglikelihood(mr_jmle_tg) - loglikelihood(mr_jmle_np)) <= 1e-12
    @test mr_nuts_tg isa BayesianMGMFRM.AdditiveFacets.Fit

    grp_roster = (person = ["P1", "P2", "P3", "P4"], study = ["reference", "reference", "receiving", "receiving"])
    grp_target = mfrm_spec((person = tbl.person, rater = tbl.rater, item = tbl.item, score = tbl.score);
        person = :person, score = :score, facets = (rater = :rater, item = :item), steps = :global, category_levels = 0:2,
        fixed_calibration = (facets = (item = Dict("I1" => -0.3),),),
        prior_sd = (facets = (rater = 0.6, item = 0.8), step = 0.6),
        population = (roster = grp_roster, person = :person, group = :study, reference = "reference",
                      coefficient_prior = Normal(0.0, 1.0), sd_prior = LogNormal(0.0, 0.4)))
    grp_fit = fit(grp_target; method = :nuts, chains = 2, warmup = 20, ndraws = 20, seed = 303)
    grp_pv = plausible_values(grp_fit)
    c_pv = contrast(grp_pv; group = "receiving", reference = "reference")
    c_fit = contrast(grp_fit; group = "receiving", reference = "reference")
    @test isequal(c_pv,BayesianMGMFRM.PortableHandoff.group_contrast(grp_pv; group = "receiving", reference = "reference"))
    @test isequal(c_fit,c_pv)
    @test_throws ArgumentError contrast(af_fit; group = "receiving", reference = "reference")

    # 4. JointRatings & OrdinalAssociation Layer-2 decomposition
    jr_rows = [
        (observation_id = "OBS_$(e)_$c", rating_event_id = "E$e", response_id = "O$o",
         person = "P$p", task = "T$t", rater = "R$r", criterion = c, score = mod(p + r + (c == "C2"), 3))
        for (e, (o, p, t, r)) in enumerate([(1,1,1,1),(2,2,2,2),(3,3,1,2),(4,4,2,1),(5,5,1,1),(6,6,2,2)])
        for c in ("C1", "C2")
    ]
    jr_criteria = [
        (criterion = "C1", levels = 0:2, direction = :higher_is_more, threshold_group = "C1"),
        (criterion = "C2", levels = 0:2, direction = :higher_is_more, threshold_group = "C2"),
    ]
    jr_prior = (
        task_sd = 1.0,
        rater_sd = (1.0, 1.0),
        step_sd = (1.0, 1.0),
        response_log_sd_mean = (-0.5, -0.5),
        response_log_sd_sd = (0.5, 0.5),
        beta_sd = (),
        person_lkj_eta = 2.0,
        response_lkj_eta = 2.0,
    )
    jr_t = BayesianMGMFRM.Models.JointRatings.S.Target(jr_rows; criteria = jr_criteria, prior = jr_prior)
    q_jr = initial_params(jr_t)
    @test :no_cross_response_pairs in validate_design(jr_t).domain_scoped_regime.reasons
    @test logprior(jr_t, q_jr) + loglikelihood(jr_t, q_jr) ≈ logposterior(jr_t, q_jr) atol = 1e-12
    @test stan_data(jr_t) isa Union{AbstractDict, NamedTuple}

    oa_prior = (
        task_sd = 1.0,
        rater_sd = (1.0, 1.0),
        step_sd = (1.0, 1.0),
        response_log_sd_mean = (-0.5, -0.5),
        response_log_sd_sd = (0.5, 0.5),
        person_lkj_eta = 2.0,
        response_lkj_eta = 2.0,
        intercept_sd = 1.0,
        person_log_sd_mean = 0.0,
        person_log_sd_sd = 0.5,
        lambda_sd = 0.5,
    )
    oa_t = BayesianMGMFRM.Models.JointRatings.OrdinalAssociation.model(
        jr_rows; criteria = jr_criteria, prior = oa_prior)
    q_oa = initial_params(oa_t) .+ 0.05 .* collect(1:length(initial_params(oa_t))) ./ 20
    @test :no_response_paired_by_multiple_raters in validate_design(oa_t).domain_scoped_regime.reasons
    @test logprior(oa_t, q_oa) + loglikelihood(oa_t, q_oa) ≈ logposterior(oa_t, q_oa) atol = 1e-12
    @test_throws ArgumentError pointwise_loglikelihood(oa_t, q_oa; unit = :rating)
    @test_throws ArgumentError stan_data(oa_t)

    # 5. RaterGroupEffects, RaterItemInteractions, CriterionCollapse & RaterDrift
    rge_fd = FacetData((
        person = ["P1","P1","P2","P2","P3","P3","P4","P4"],
        rater = ["R1","R2","R1","R2","R1","R2","R1","R2"],
        item = ["I1","I2","I2","I1","I1","I2","I2","I1"],
        group = ["G1","G1","G1","G1","G2","G2","G2","G2"],
        score = [0,1,1,2,0,1,2,2],
    ); person = :person, rater = :rater, item = :item, score = :score, group = :group, category_levels = [0, 1, 2])
    rge_p = BayesianMGMFRM.Models.RaterGroupEffects.Prior(
        person_sd = 1.0, group_mean_sd = 1.0, item_sd = 1.0, rater_sd = 1.0,
        step_sd = 1.0, interaction_logmean = -0.5, interaction_logsd = 0.5)
    rge_t = BayesianMGMFRM.Models.RaterGroupEffects.model(rge_fd; prior = rge_p)
    q_rge = initial_params(rge_t)
    @test validate_design(rge_t).identified == true
    @test length(parameter_names(rge_t; scale = :raw)) == length(q_rge)
    @test !isempty(parameter_names(rge_t; scale = :model))
    @test logprior(rge_t, q_rge) + loglikelihood(rge_t, q_rge) ≈ logposterior(rge_t, q_rge) atol = 1e-12
    @test_throws ArgumentError stan_data(rge_t)

    rge_rec = fit(rge_t; chains = 4, warmup = 15, ndraws = 15, seed = 104)
    @test facet_summary(rge_rec; facet = :person).n_levels == 4
    @test ranking(rge_rec; facet = :person).n_levels == 4
    @test 0.0 <= reliability(rge_rec; facet = :person).reliability <= 1.0
    @test classification(rge_rec; cutoff = 0.0).cohort.n_people == 4
    @test_throws ArgumentError waic(rge_rec)
    @test_throws ArgumentError psis_loo(rge_rec)
    @test_throws ArgumentError prior_sensitivity(rge_rec, :alt)

    rii_p = BayesianMGMFRM.Models.RaterItemInteractions.Prior(
        person_sd = 1.0, item_sd = 1.0, rater_sd = 1.0, step_sd = 1.0,
        interaction_logmean = -0.5, interaction_logsd = 0.5)
    rii_t = BayesianMGMFRM.Models.RaterItemInteractions.model(fd; prior = rii_p)
    q_rii = initial_params(rii_t)
    @test validate_design(rii_t).identified == true
    @test logprior(rii_t, q_rii) + loglikelihood(rii_t, q_rii) ≈ logposterior(rii_t, q_rii) atol = 1e-12
    @test_throws ArgumentError stan_data(rii_t)

    cc_p = BayesianMGMFRM.Models.CriterionCollapse.Prior(
        person_precision_shape = 2.0, person_precision_rate = 2.0,
        rater_precision_shape = 2.0, rater_precision_rate = 2.0,
        step_sd = 1.0, class_alpha = 1.0, class_beta = 1.0)
    cc_t = BayesianMGMFRM.Models.CriterionCollapse.model(fd; prior = cc_p)
    q_cc = initial_params(cc_t)
    @test_throws ArgumentError pointwise_loglikelihood(cc_t, q_cc)
    @test_throws ArgumentError stan_data(cc_t)
    @test logprior(cc_t, q_cc) + loglikelihood(cc_t, q_cc) ≈ logposterior(cc_t, q_cc) atol = 1e-12

    rd_rows = [
        (event_id = "ev1", performance = "P1", rater = "R1", time = "T1", score = 0),
        (event_id = "ev2", performance = "P1", rater = "R2", time = "T2", score = 1),
        (event_id = "ev3", performance = "P2", rater = "R1", time = "T2", score = 2),
        (event_id = "ev4", performance = "P2", rater = "R2", time = "T1", score = 1),
    ]
    rd_t = BayesianMGMFRM.Models.RaterDrift.model(
        rd_rows; categories = 3, time_ticks = [1, 2], time_labels = ["T1", "T2"],
        time_unit = "year", process = :rw1, innovation_log_sd_mean = -1.0)
    q_rd = initial_params(rd_t)
    @test validate_design(rd_t).passed == true
    @test length(parameter_names(rd_t; scale = :raw)) == length(q_rd)
    @test logprior(rd_t, q_rd) + loglikelihood(rd_t, q_rd) ≈ logposterior(rd_t, q_rd) atol = 1e-12
    @test sum(pointwise_loglikelihood(rd_t, q_rd)) ≈ loglikelihood(rd_t, q_rd) atol = 1e-12
    val_rd, grad_rd = logdensity_and_gradient(rd_t, q_rd)
    @test val_rd ≈ logposterior(rd_t, q_rd) atol = 1e-12
    @test grad_rd ≈ ForwardDiff.gradient(z -> logposterior(rd_t, z), q_rd) atol = 1e-8
    @test stan_data(rd_t).N == 4

    # 6. ScaleIdentifiedMGMFRM Layer-1 & Layer-2 contract
    sim_sp = mfrm_spec(fd; family = :mgmfrm, dimensions = 1, thresholds = :partial_credit, q_matrix = trues(2, 1))
    sim_t = BayesianMGMFRM.Models.scale_identified_target(sim_sp; log_loading_sd = 0.25)
    q_sim = initial_params(sim_t) .+ 0.1
    @test validate_design(sim_t).passed && validate_design(sim_t).identified
    @test contract(sim_t).loading_scope === :ability_only
    @test logprior(sim_t, q_sim) + loglikelihood(sim_t, q_sim) ≈ logposterior(sim_t, q_sim) atol = 1e-12
    @test sum(pointwise_loglikelihood(sim_t, q_sim)) ≈ loglikelihood(sim_t, q_sim) atol = 1e-12
    v_sim, g_sim = logdensity_and_gradient(sim_t, q_sim)
    @test abs(v_sim - logposterior(sim_t, q_sim)) <= 1e-12
    @test maximum(abs.(g_sim .- ForwardDiff.gradient(z -> logposterior(sim_t, z), q_sim))) <= 1e-12
    @test stan_data(sim_t)["N"] == 24
end
