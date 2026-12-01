using BayesianMGMFRM, Test, LinearAlgebra
using BayesianMGMFRM.GlassBox
using BayesianMGMFRM: fit
@testset "External calibration in named group contrasts" begin
    groups=repeat([:left,:reference,:right],inner=24)
    ids=collect(eachindex(groups)); practice=repeat([-1.,1.],36)
    person=repeat(ids,inner=6); item=repeat(["a","b","a","b","a","b"],length(ids))
    totals=[0,1,2,2,2,3,3,4,4,4,5,6]
    score=map(eachindex(person)) do k
        i=person[k]
        shift=groups[i]==:left ? -1 : Int(groups[i]==:right)
        t=clamp(totals[mod1(cld(i,2),12)]+shift,0,6)
        Int(mod(k+cld(i,2),6)<t)
    end
    data=(;person,item,score,occasion=collect(eachindex(person)))
    roster=(id=ids,group=groups,x=practice)
    # This comparison conditions on a fixed reference-group origin in both fits.
    pop=(;roster,person=:id,group=:group,reference=:reference,covariates=(:x,),intercept=false)
    opts=(person=:person,score=:score,facets=(item=:item,),category_levels=0:1,population=pop,assessment=:occasion)
    anchors=[(block=:item,level="a",estimate=-.65),(block=:item,level="b",estimate=.35)]
    V=[.04 -.018;-.018 .09]
    transfer=(coordinates=anchors,covariance=V)
    function fixed_fit(v; intercept=false)
        spec=mfrm_spec(data;opts...,population=merge(pop,(;intercept)),fixed_calibration=(facets=(item=Dict("a"=>v[1],"b"=>v[2]),),),prior=:none)
        fit(spec;method=:mmle,quad_points=41)
    end
    estimates(v) = design_summary(fixed_fit(v)).population.coefficients
    spec=mfrm_spec(data;opts...,calibration=transfer,prior=:none)
    f=fit(spec;method=:mmle,quad_points=41); s=design_summary(f)
    @test qualify(f).qualified && s.calibration.status==:available
    @test contract(f).calibration_uncertainty==(method=:two_stage_delta,applies_to=:pairwise_group_contrasts,status=:available)
    @test_throws ArgumentError fit(spec;method=:jmle)
    @test_throws ArgumentError fit(spec;method=:mmle,estimate_mean=true)
    @test ismissing(s.population_mean_se)
    @test_throws ArgumentError contrast(f;group=missing,reference=:reference)
    cs=s.calibration.contrasts
    @test getproperty.(cs,:group)==[:left,:right] && all(c->c.reference==:reference,cs)
    v=getproperty.(anchors,:estimate);h=.001
    fixed=estimates(v)
    @test getproperty.(fixed,:estimate)≈getproperty.(s.population.coefficients,:estimate) atol=1e-8
    @test s.population.coefficients[3].se≈fixed[3].se
    for j in eachindex(v)
        d=zeros(2);d[j]=h
        hi=estimates(v+d);lo=estimates(v-d)
        for (i,r) in enumerate(cs)
            @test r.gradient[j] ≈ (hi[i].estimate-lo[i].estimate)/(2h) atol=2e-5
        end
    end
    for (i,r) in enumerate(cs)
        @test r.conditional_se≈fixed[i].se && r.propagated_se==s.population.coefficients[i].se
        @test r.propagated_se^2 ≈ fixed[i].se^2+dot(r.gradient,V*r.gradient)
    end
    alt=fit(mfrm_spec(map(reverse,data);opts...,calibration=(coordinates=reverse(anchors),
        covariance=V[end:-1:1,end:-1:1]),prior=:none);method=:mmle,quad_points=41)
    @test getproperty.(design_summary(alt).calibration.contrasts,:propagated_se)≈getproperty.(cs,:propagated_se)
    refs=Dict("a"=>-.65,"b"=>.35)
    a=anchor_linking_summary(data,f;block=:item,reference=refs,interval=.90)
    @test a.panel.status==:group_contrasts && ismissing(a.panel_conditional_se)
    @test a.panel.contrasts[2].summary.upper≈cs[2].estimate+1.6448536269514722*cs[2].propagated_se
    mktempdir() do dir
        save_fit(joinpath(dir,"f.jls"),f)
        @test design_summary(load_fit(joinpath(dir,"f.jls"))).calibration==s.calibration
        save_report(joinpath(dir,"f.json"),f)
        restored=load_report(joinpath(dir,"f.json")).summary
        @test [r.propagated_se for r in restored.calibration.contrasts]==[r.propagated_se for r in cs]
        @test all(g->g.kind=="symbol",restored.population.design.group_labels)
    end
    # Propagate the sensitivity of the requested difference, including when neither
    # group is the model reference. Refit all nuisance parameters at perturbed anchors.
    for intercept in (false, true)
        linked = intercept ? fit(mfrm_spec(data;opts...,population=merge(pop,(;intercept)),
            calibration=transfer,prior=:none);method=:mmle,quad_points=41) : f
        hard = fixed_fit(v;intercept)
        linked_summary = design_summary(linked)
        @test qualify(linked).qualified
        hard_report = anchor_linking_summary(data,hard;block=:item,reference=refs)
        wave = anchor_linking_summary(data,linked;block=:item,reference=refs)
        for (j,label) in enumerate((:left,:right))
            c = contrast(linked;group=label,reference=:reference)
            conditional = contrast(hard;group=label,reference=:reference)
            row = linked_summary.calibration.contrasts[j]
            @test row.term == "group[$(repr(label))]"
            @test row.estimate ≈ c.estimate ≈ conditional.estimate
            @test c.se ≈ row.propagated_se ≈ wave.panel.contrasts[j].summary.se
            @test c.conditional_se ≈ conditional.se ≈ wave.panel.contrasts[j].conditional.se
            @test c.upper ≈ wave.panel.contrasts[j].summary.upper
            @test hard_report.panel.contrasts[j].summary.estimate ≈ conditional.estimate
            @test hard_report.panel.contrasts[j].summary.se ≈ conditional.se
            @test linked_summary.population.coefficients[Int(intercept)+j].sandwich_se ≈ c.sandwich_se
        end
        pair = (group=:left,reference=:right)
        gradient = map(eachindex(v)) do j
            d = zeros(length(v)); d[j] = h
            plus = contrast(fixed_fit(v+d;intercept);pair...).estimate
            minus = contrast(fixed_fit(v-d;intercept);pair...).estimate
            (plus-minus)/(2h)
        end
        external_variance = dot(gradient,V*gradient)
        for se_type in (:observed,:sandwich)
            c = contrast(linked;pair...,se_type)
            conditional = contrast(hard;pair...,se_type)
            reverse_c = contrast(linked;group=:right,reference=:left,se_type)
            @test c.uncertainty_basis === :two_stage_delta
            @test c.calibration_variance ≈ external_variance atol=1e-7
            @test c.se^2 ≈ conditional.se^2 + external_variance atol=1e-7
            @test c.lower ≈ -reverse_c.upper
        end
        if intercept
            @test first(linked_summary.population.coefficients).term == "intercept"
            @test first(linked_summary.population.coefficients).se ≈ first(design_summary(hard).population.coefficients).se
            # Pre-fix native records with a free intercept stored the preceding coefficient's sensitivity.
            rec = linked.record
            old_rows = [merge(row,(term=rec.summary.population.coefficients[i].term,))
                for (i,row) in enumerate(rec.summary.calibration.contrasts)]
            old_summary = merge(rec.summary,(calibration=merge(rec.summary.calibration,(contrasts=old_rows,)),))
            old_record = merge(rec,(summary=old_summary,))
            F = BayesianMGMFRM.FrequentistMFRM
            old_fit = F.Fit(merge(old_record,(content_hash=F._frequentist_fit_digest(old_record),)))
            mktempdir() do dir
                path = save_fit(joinpath(dir,"legacy.jls"),old_fit)
                @test_throws ArgumentError load_fit(path)
            end
        end
    end
    # One binary response per person at zero difficulty cannot identify each group SD at mean zero.
    weak=(person=1:16,item=fill("a",16),score=repeat([0,1],8))
    wpop=(roster=(id=1:16,group=repeat([:reference,:other],inner=8)),person=:id,group=:group,reference=:reference)
    wc=(coordinates=[(block=:item,level="a",estimate=0.)],covariance=ones(1,1))
    wf=fit(mfrm_spec(weak;person=:person,score=:score,facets=(item=:item,),category_levels=0:1,
                     population=wpop,calibration=wc,prior=:none);method=:mmle)
    fail=design_summary(wf)
    @test !qualify(wf).qualified && fail.calibration.status==:unqualified_receiving_information
    unavailable = contrast(wf;group=:other,reference=:reference)
    @test ismissing(unavailable.se) && ismissing(unavailable.lower) && ismissing(unavailable.p_value)
    @test unavailable.calibration_status === :unqualified_receiving_information
    @test ismissing(only(fail.calibration.contrasts).gradient) && ismissing(only(fail.population.coefficients).se)
end

@testset "Linked writers versus independent marginal likelihood" begin
    # Independent grid likelihood, refitted at perturbed calibrations on the shipped data.
    dir = joinpath(pkgdir(BayesianMGMFRM),"examples","data")
    readrows(file) = split.(readlines(joinpath(dir,file))[2:end], ',')
    y, r = readrows("linked-ratings.csv"), readrows("linked-roster.csv")
    ratings = (id=first.(y), item=getindex.(y,2), score=parse.(Int,last.(y)))
    roster = (id=first.(r), study=getindex.(r,2), practice=parse.(Float64,last.(r)))
    pop = (;roster,person=:id,group=:study,reference="reference",covariates=(:practice,),intercept=false)
    anchors = [(block=:item,level="I1",estimate=-.8799525660158152),
        (block=:item,level="I3",estimate=.1629887813107852),
        (block=:steps,owner=:global,level=:global,upper_category=1,estimate=-.5813041074364447)]
    V = [.029057094118333744 .010347430599890815 .004305871093291494
         .010347430599890815 .025002266317880276 .00028524505836512653
         .004305871093291494 .00028524505836512653 .016314441428518785]
    spec = mfrm_spec(ratings;person=:id,score=:score,facets=(item=:item,),category_levels=0:3,
        population=pop,calibration=(coordinates=anchors,covariance=V),prior=:none)
    f = fit(spec;method=:mmle,quad_points=81)
    c = contrast(f;group="receiving",reference="reference")
    @test qualify(f).qualified
    @test [c.estimate,c.conditional_se,c.se] ≈ [.603073492424,.175715507909,.204466439851] atol=1e-7
    @test only(design_summary(f).calibration.contrasts).gradient ≈
        [.268849062670,.468833363669,-.304499399193] atol=1e-7
end
