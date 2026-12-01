using BayesianMGMFRM, Test, LinearAlgebra, ForwardDiff, Statistics
using BayesianMGMFRM.GlassBox
using BayesianMGMFRM.Legacy
using Distributions: Normal, LogNormal
@testset "Named subset means on substantive scalar facet locations" begin
    ids = ["a","b","c","d","e"]
    table = (person=repeat(1:10,inner=5),item=repeat(ids,10),
             score=[Int(mod(i+2j,5) < (2+isodd(j))) for i in 1:10 for j in eachindex(ids)])
    opts=(person=:person,score=:score,facets=(item=:item,),category_levels=0:1)
    group=(block=:item,levels=["c","a","b"],mean=.4)
    make(gs;kw...)=mfrm_spec(table;opts...,fixed_calibration=(groups=gs,),(haskey(kw,:prior_sd) || haskey(kw,:prior) ? (;) : (;prior=:none))...,kw...)
    par=(person=1.,facets=(item=.7,),step=0.)
    b=make((group,);prior_sd=par,intercept=Normal(.2,.9))
    op=b.operator
    bm=first(op.block_meta)
    C=Matrix(op.J_model[bm.model_range,bm.eta_range])
    origin=op.xi0_model[bm.model_range]
    P=C*C'
    w=[1.,1.,1.,0.,0.]/3
    @test size(C)==(5,4) && C'*C≈I
    @test origin≈[.4,.4,.4,0.,0.] && norm(w'*C)<2e-15
    @test P≈I-w*w'/dot(w,w)
    @test isempty(intersect(op.fixed_model_names,op.model_names[bm.model_range]))
    for v in ([1.,-1.,0.,0.,0.],[1.,0.,-1.,0.,0.],[0.,1.,-1.,0.,0.])
        @test .7^2*dot(v,P*v)≈2*.7^2
    end
    @test design_summary(b).facets[1].unit_contrast_sd==.7
    hyper=make([group];prior_sd=merge(par,(facets=(item=LogNormal(log(.8),.5),),)))
    @test design_summary(hyper).facets[1].unit_contrast_sd_prior_median≈.8
    @test ismissing(design_summary(hyper).facets[1].unit_contrast_sd)
    q=collect(range(-.6,.7,length=length(initial_params(b))))
    @test dot(w,coordinates(b,q).structural_model[bm.model_range])≈.4
    @test last(logdensity_and_gradient(b,q))≈ForwardDiff.gradient(z->logposterior(b,z),q) atol=1e-11
    fixed=(groups=[group,(block=:item,levels=("b","c","d"),sum=1.5),
                         (block=:item,levels=reverse(group.levels),sum=1.2)],facets=(item=Dict("e"=>.7),))
    spec=mfrm_spec(table;opts...,fixed_calibration=fixed,prior=:none)
    L=[1 1 1 0 0;0 1 1 1 0;0 0 0 0 1]
    for t in (table,map(reverse,table))
        s=mfrm_spec(t;opts...,fixed_calibration=fixed,prior=:none)
        m=first(s.operator.block_meta)
        pos=[only(findall(==(id),m.levels)) for id in ids]
        J=Matrix(s.operator.J_model[m.model_range[pos],m.eta_range])
        @test norm(L*J)<2e-14 && J'*J≈I
        @test L*s.operator.xi0_model[m.model_range[pos]]≈[1.2,1.5,.7]
        @test J*J'≈I-L'*((L*L')\L)
        @test "item[\"e\"]" in s.operator.fixed_model_names
        @test only(design_summary(s).fixed_calibration.dimensions)==(block=:item,n_levels=5,constraint_rank=3,free_locations=2)
    end
    disjoint=make([group,(block=:item,levels=("d","e"),sum=-1.)])
    @test only(disjoint.spec_record.fixed_calibration.dimensions).free_locations==3
    fixed_all=make([(block=:item,levels=[k],mean=.1i) for (i,k) in enumerate(ids)])
    @test size(fixed_all.operator.J_model,2)==0 && all(in(fixed_all.operator.fixed_model_names),fixed_all.operator.model_names)
    for bad in ([],[merge(group,(levels=["a","a"],))],[merge(group,(levels=["u"],))],
                [merge(group,(levels=["a",true],))],[merge(group,(levels=[],))],[merge(group,(mean=Inf,))],
                [merge(group,(sum=1.,))],[merge(group,(block=:rater,))],[group,merge(group,(mean=.5,))])
        @test_throws ArgumentError make(bad)
    end
    @test_throws ArgumentError mfrm_spec(table;opts...,fixed_calibration=(facets=(item=Dict("a"=>1.),),
        groups=[(block=:item,levels=["a"],mean=0.)]),prior=:none)
    # Independent elimination coordinates for the joint Hessian; no extremes in this design.
    f=fit(make([group]);method=:jmle)
    @test qualify(f).qualified
    items=f.record.facet_measures
    bhat=[r.estimate for r in items]
    th=[r.estimate for r in f.record.person_scores]
    θ=length(th)
    expand(v)=[v[1],v[2],3*.4-v[1]-v[2],v[3],v[4]]
    function nll(z)
        loc=expand(z[θ+1:end])
        sum(enumerate(table.score)) do (i,y)
            x=z[table.person[i]]-loc[mod1(i,5)]
            log1p(exp(x))-y*x
        end
    end
    z=vcat(th,bhat[[1,2,4,5]])
    @test norm(ForwardDiff.gradient(nll,z),Inf)<1e-5
    H=ForwardDiff.hessian(nll,z)
    D=ForwardDiff.jacobian(expand,z[θ+1:end])
    cov=D*inv(Symmetric(H))[θ+1:end,θ+1:end]*D'
    @test norm(cov-f.record.covariance.matrix[1:5,1:5],Inf)<1e-8
    @test sqrt.(diag(cov))≈[r.se for r in items] && norm(cov*w)<1e-14
    mixed = (person=table.person,item=Any[x=="b" ? :a : x for x in table.item],score=table.score)
    mixed_cal = (groups=[(block=:item,levels=Any[:a,"a"],sum=.8)],)
    fm = fit(mfrm_spec(mixed;opts...,fixed_calibration=mixed_cal,prior=:none);method=:jmle)
    mktempdir() do dir
        path=joinpath(dir,"mixed.json")
        save_report(path,fit_report(fm))
        labels=only(load_report(path).summary.fixed_calibration.groups).level_labels
        @test Set(l.kind for l in labels)==Set(["string","symbol"]) && all(l->l.value=="a",labels)
    end
    # FacetSpec keeps pre-existing hard anchors alongside the new group restriction.
    fd=FacetData(table;person=:person,item=:item,rater=nothing,score=:score,category_levels=0:1)
    fs=mfrm_spec(fd;thresholds=:rating_scale,anchors=[(block=:item,level="e",value=.7)])
    both=mfrm_spec(fs;fixed_calibration=(groups=[group],),prior=:none)
    @test only(both.spec_record.fixed_calibration.dimensions).free_locations==3
    @test both.spec_record.fixed_calibration.anchors[1].level=="e"
end

@testset "MMLE subset reference, original-scale covariance and persistence" begin
    ids = ["a","b","c","d","e"]
    table = (person=repeat(1:20,inner=5),item=repeat(ids,20),
             score=[mod(3p+2i+p*i,7) % 3 for p in 1:20 for i in 1:5])
    options = (person=:person,score=:score,facets=(item=:item,),category_levels=0:2,prior=:none)
    steps = (owner=:global,values=Dict(:global=>Dict(1=>-.3,2=>.3)))
    specification(levels,value) = mfrm_spec(table;options...,fixed_calibration=(
        groups=[(block=:item,levels,mean=value)],steps))
    settings = (method=:mmle,estimate_mean=true,population_sd=1.,quad_points=61)
    reference = fit(specification(ids,0.);settings...)
    shifted = fit(specification(["c","a","b"],.4);settings...)
    @test qualify(reference).qualified && qualify(shifted).qualified
    a, b = reference.record, shifted.record
    # Effective difficulties on a zero-mean population scale and their joint covariance.
    gamma = a.full_parameters[1:5] .- a.summary.population_mean
    transform = hcat(Matrix(a.mrcml_operator.J_model[1:5,:]),-ones(5))
    covariance = transform * a.covariance.free_covariance * transform'
    weights = [1.,1.,1.,0.,0.]/3
    delta = .4 - dot(weights,gamma)
    projection = I - ones(5)*weights'
    @test b.summary.population_mean ≈ delta atol=1e-7
    @test b.summary.population_mean_se ≈ sqrt(dot(weights,covariance*weights)) atol=1e-7
    @test b.full_parameters[1:5] ≈ gamma .+ delta atol=1e-7
    @test b.covariance.matrix[1:5,1:5] ≈ projection*covariance*projection' atol=1e-7
    @test b.summary.deviance ≈ a.summary.deviance atol=1e-7
    @test abs(dot(weights,b.full_parameters[1:5])-.4) < 1e-12
    @test norm(b.covariance.matrix[1:5,1:5]*weights) < 1e-12
    baseline = Dict(zip(ids,a.full_parameters[1:5]))
    report = anchor_linking_summary(table,shifted;block=:item,reference=baseline)
    @test report.mode === :group_constraint && report.panel.status === :estimated
    @test report.panel.summary.estimate ≈ delta atol=1e-7
    @test report.panel.summary.se == b.summary.population_mean_se
    @test only(report.groups).member_free_df == 2
    @test report.common_reference_shift === :confounded_with_panel_location
    permuted = map(reverse,table)
    alternative = mfrm_spec(permuted;options...,fixed_calibration=(
        groups=[(block=:item,levels=["b","a","c"],sum=1.2)],steps))
    reordered = fit(alternative;settings...)
    @test qualify(reordered).qualified
    @test design_summary(reordered).population_mean ≈ delta atol=1e-7
    @test design_summary(reordered).population_mean_se ≈ b.summary.population_mean_se atol=1e-7
    mktempdir() do dir
        native = joinpath(dir,"fit.jls")
        save_fit(native,shifted)
        restored = load_fit(native)
        @test isequal(design_summary(restored),design_summary(shifted))
        @test isequal(anchor_linking_summary(table,restored;block=:item,reference=baseline),report)
        receipt = save_report(joinpath(dir,"link.json"),report;return_receipt=true)
        portable = load_report(receipt.path;expected_sha256=receipt.sha256)
        @test portable.panel.summary.estimate == report.panel.summary.estimate
        @test portable.panel.summary.se == report.panel.summary.se
        @test portable.panel.summary.lower == report.panel.summary.lower
        @test portable.panel.summary.upper == report.panel.summary.upper
        @test only(portable.groups).levels == only(report.groups).levels
        @test Set(only(portable.groups).levels) == Set(["c","a","b"])
        @test only(portable.groups).value == .4
    end
end

@testset "Independent source subset mean, covariance and interval" begin
    ids = ["a","b","c","d","e"]
    source_data = (person=repeat(1:20,inner=5),item=repeat(ids,20),
                   score=[mod(3p+2i+p*i,7)%3 for p in 1:20 for i in 1:5])
    receiving_data = merge(source_data,(score=[mod(2p+3i+p*i,11)%3 for p in 1:20 for i in 1:5],))
    levels = ["c","a","b"]
    options = (person=:person,score=:score,facets=(item=:item,),category_levels=0:2,prior=:none)
    settings = (method=:mmle,estimate_mean=true,population_sd=1.,quad_points=61)
    fixed = (groups=[(block=:item,levels=ids,mean=.8)],steps=(owner=:global,values=Dict(:global=>Dict(1=>-.3,2=>.3))))
    source = fit(mfrm_spec(source_data;options...,fixed_calibration=fixed);settings...)
    ref = anchor_linking_summary(source;block=:item,levels)
    receiving = fit(mfrm_spec(receiving_data;options...,fixed_calibration=ref.fixed_calibration);settings...)
    report = anchor_linking_summary(source,receiving;block=:item,levels,independent_panels=true)
    r = source.record
    T = hcat(Matrix(r.mrcml_operator.J_model[1:5,:]),-ones(5))
    V = T*r.covariance.free_covariance*T'
    @test ref.reference_variance ≈ sum(V[1:3,1:3])/9
    @test ref.reference_mean ≈ mean(r.full_parameters[1:3])-r.summary.population_mean
    s = design_summary(receiving)
    @test report.panel.summary.estimate ≈ s.population_mean atol=1e-10
    @test report.panel.conditional.se ≈ s.population_mean_se
    @test report.panel.summary.se ≈ hypot(s.population_mean_se,ref.reference_se)
    @test_throws ArgumentError anchor_linking_summary(source,source;block=:item,levels,independent_panels=true)
    @test_throws ArgumentError anchor_linking_summary(source,receiving;block=:item,levels,independent_panels=false)
    @test_throws ArgumentError anchor_linking_summary(source;block=:item,levels=["unknown"])
    mktempdir() do dir
        receipt = save_report(joinpath(dir,"comparison.json"),report;return_receipt=true)
        restored = load_report(receipt.path;expected_sha256=receipt.sha256)
        @test collect(restored.levels)==levels
        @test restored.panel.summary.upper == report.panel.summary.upper
        @test restored.panel.conditional.se == report.panel.conditional.se
    end
end
