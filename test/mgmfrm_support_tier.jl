using BayesianMGMFRM
using Random
using Test

const _TIER_SIM = BayesianMGMFRM.ScaleIdentifiedMGMFRM

function _tier_table(n_items::Int; seed::Int = 20261129)
    rng = MersenneTwister(seed)
    person, item, rater, score = String[], String[], String[], Int[]
    for p in 1:12, i in 1:n_items, r in 1:3
        push!(person, "P$p"); push!(item, "I$i"); push!(rater, "R$r"); push!(score, rand(rng, 0:4))
    end
    return (; person, item, rater, score)
end

function _tier_target(q; kwargs...)
    return mfrm_spec(_tier_table(size(q, 1)); person = :person, score = :score,
        facets = (item = :item, rater = :rater), steps = :item, category_levels = 0:4,
        prior = :default, q_matrix = Bool.(q), kwargs...)
end

@testset "Models namespace and MGMFRM support tiers" begin
    @test BayesianMGMFRM.Experimental === BayesianMGMFRM.Models
    @test BayesianMGMFRM.Experimental.fit === BayesianMGMFRM.Models.fit
    @test parentmodule(BayesianMGMFRM.Models.StarAssociation) === BayesianMGMFRM.Models

    q2 = Bool[1 0; 1 0; 0 1; 0 1]
    for correlation in (:independent, :lkj), logit_scale in (1.7, 1.0)
        t = _tier_target(q2; correlation, logit_scale)
        tier = _TIER_SIM.support_tier(t)
        @test tier.status === :domain_scoped
        @test isempty(tier.reasons)
        @test _TIER_SIM.contract(t).status === :domain_scoped
        @test validate_design(t).support_tier == tier
    end
    @test _TIER_SIM.support_tier(_tier_target(q2; steps = :rater)).status === :domain_scoped

    anchor_target = _tier_target(q2; scale_identification = :anchor_item)
    anchor = _TIER_SIM.support_tier(anchor_target)
    @test anchor.status === :domain_scoped
    @test isempty(anchor.reasons)
    anchor_design = validate_design(anchor_target)
    @test !anchor_design.label_permutation_invariant
    @test any(w -> occursin("anchor_item", w), anchor_design.warnings)
    @test !(:anchor_item_scale_identification_experimental in anchor_design.domain_scoped_regime.reasons)

    one = _TIER_SIM.support_tier(_tier_target(trues(4, 1)))
    @test one.status === :experimental
    @test one.reasons == (:unidimensional_restriction_not_assessed,)

    three = _TIER_SIM.support_tier(_tier_target(Bool[1 0 0; 1 0 0; 0 1 0; 0 1 0; 0 0 1; 0 0 1]; correlation = :lkj))
    @test three.status === :experimental
    @test three.reasons == (:three_dimensional_convergence_unresolved,)

    cross = _TIER_SIM.support_tier(_tier_target(Bool[1 0; 1 0; 0 1; 0 1; 1 1]))
    @test cross.status === :experimental
    @test :within_item_cross_loadings in cross.reasons

    contract = BayesianMGMFRM.Models.surface_contract(:mgmfrm)
    @test contract.status === :domain_scoped
    @test contract.default_route.status === :domain_scoped
    @test BayesianMGMFRM.Models.surface_contract(:gmfrm).default_route === nothing
end

@testset "Explicit prior domains are checked for the actual rating design" begin
    M = BayesianMGMFRM.Models
    scales = (person_sd=1.,rater_sd=.4,item_sd=.6,log_discrimination_sd=.3,log_consistency_sd=.35,step_sd=.5)
    for (D, K, pure, status) in ((2,4,true,:domain_scoped),(2,4,false,:experimental),(2,2,true,:experimental),(3,4,true,:experimental))
        table = _tier_table(2D)
        data = FacetData(merge(table,(score=mod.(table.score,K),)); person=:person,item=:item,rater=:rater,score=:score,category_levels=0:K-1)
        Q = [cld(i,2)==d for i in 1:2D,d in 1:D]
        pure || (Q[1,2]=true)
        spec = mfrm_spec(data; family=:mgmfrm,dimensions=D,q_matrix=Q)
        for prior in (M.GeneralizedPrior(;scales...),M.NormalizedMGMFRMPrior(;prior_model=:exchangeable,scales...))
            @test M.surface_contract(spec;prior).status === status
            @test validate_design(spec;prior).domain_scoped_regime.passed == (status === :domain_scoped)
        end
        if D==3
            model=M.correlated(spec;scales,lkj_eta=2.)
            @test M.surface_contract(model).status === :domain_scoped
            @test validate_design(model).domain_scoped_regime.passed
            @test M.surface_contract(model).target_identity==M.Correlated3D.contract(model).target_identity
        elseif pure && K>=3
            model=M.correlated(spec;lkj_eta=2)
            @test M.surface_contract(model;prior=M.GeneralizedPrior(;scales...)).status === :domain_scoped
            @test validate_design(model).domain_scoped_regime.passed
            @test_throws ArgumentError validate_design(model;prior=M.NormalizedMGMFRMPrior(;prior_model=:exchangeable,scales...))
        end
    end
end

@testset "Independent raw-prior fit publishes its validated estimation tier" begin
    B = BayesianMGMFRM
    table = _tier_table(4)
    data = FacetData(table; person=:person, item=:item, rater=:rater, score=:score, category_levels=0:4)
    spec = mfrm_spec(data; family=:mgmfrm, dimensions=2, q_matrix=Bool[1 0; 1 0; 0 1; 0 1])
    prior = B.Models.GeneralizedPrior(; person_sd=.7, rater_sd=.4, item_sd=.6,
        log_discrimination_sd=.3, log_consistency_sd=.35, step_sd=.5)
    f = B.Models.fit(spec; prior, chains=2, warmup=4, ndraws=4, seed=291104, max_depth=2)
    @test B.fit_metadata(f).status_policy.estimation_status === :domain_scoped
    @test !diagnostics(f).experimental_public
    @test diagnostics(f; view=:public).stability === :domain_scoped
    artifact = B.fit_artifact(f; view=:public, include_environment=false)
    @test artifact.stability === artifact.fit_metadata.stability === :domain_scoped
    report = B.fit_report(f; view=:public, include_artifact=false, include_loo=false,
        include_waic=false, include_posterior_predictive=false, include_calibration=false)
    @test report.status === :domain_scoped
end
