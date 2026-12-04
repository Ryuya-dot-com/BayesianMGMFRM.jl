"""scalar criterion collapse with one persistent latent class per rater."""
module CriterionCollapse
import BayesianMGMFRM as B
import LogDensityProblems as L
using LinearAlgebra, Statistics, Serialization, JSON3
const RI=B.Models.RaterItemInteractions
const SF=B.SpecialFunctions

"""
    Prior(; person_precision_shape, person_precision_rate,
        rater_precision_shape, rater_precision_rate, step_sd,
        class_alpha, class_beta)

Explicit Gamma(shape, rate) priors for person/rater precision, independent
Normal(0, step_sd) criterion steps and Beta(class_alpha, class_beta) class
proportion. Locations are exchangeable, finite-panel sum-zero normals with
conditional marginal SD equal to inverse square-root precision. Gamma uses
RATE, not scale. This is not the author-code last-level prior or a scientific
default. Positive shapes are proper but can imply infinite marginal moments.
"""
struct Prior
    person_precision_shape::Float64
    person_precision_rate::Float64
    rater_precision_shape::Float64
    rater_precision_rate::Float64
    step_sd::Float64
    class_alpha::Float64
    class_beta::Float64
    function Prior(;person_precision_shape,person_precision_rate,rater_precision_shape,
            rater_precision_rate,step_sd,class_alpha,class_beta)
        xs=(person_precision_shape,person_precision_rate,rater_precision_shape,
            rater_precision_rate,step_sd,class_alpha,class_beta)
        all(x->x isa Real && !(x isa Bool) && isfinite(x) && x>0,xs) ||
            throw(ArgumentError("Prior parameters must be finite positive real numbers."))
        ys=Float64.(xs)
        all(x->isfinite(x) && x>0,ys) && all(isfinite,(SF.loggamma(ys[1]),
            SF.loggamma(ys[3]),SF.logbeta(ys[6],ys[7]),log(ys[5]))) ||
            throw(ArgumentError("Prior parameters or normalization are not representable."))
        new(ys...)
    end
end
_prior(p::Prior)=(; (n=>getfield(p,n) for n in fieldnames(Prior))...)

struct Target
    data::B.FacetData
    prior::Prior
    P::Int
    R::Int
    I::Int
    K::Int
    person::Vector{Int}
    criterion::Vector{Int}
    rater::Vector{Int}
    score::Vector{Int}
    H::NTuple{7,Float64}
    halo::Bool
    Qp::Matrix{Float64}
    Qr::Matrix{Float64}
    allocation::NamedTuple
end

"""
    model(data::FacetData; prior::Prior)

Prepare the scalar fixed-coefficient criterion-collapse mixture. `item` means
criterion; each person ID must denote the same performance across criteria and
raters. Requires at least two persons, raters and criteria, at least three
common categories, no duplicate person/criterion/rater row, every rater/criterion
cell and connected person-cell allocation. Missing individual ratings are
allowed. Optional facets and other model combinations are rejected. This screen
does not establish distinct criterion profiles or reliable class identification.
"""
function model(data::B.FacetData;prior::Prior)
    isempty(data.optional) || throw(ArgumentError("CriterionCollapse fits only person, item (criterion) and rater; optional facets are not supported."))
    d=B.FacetData(RI._table(data);person=:person,item=:item,rater=:rater,score=:score,
        category_levels=copy(data.category_levels))
    P,R,I,K=length(d.person_levels),length(d.rater_levels),length(d.item_levels),length(d.category_levels)
    min(P,R,I)>=2 && K>=3 || throw(ArgumentError("Requires two persons, raters and criteria, and three common categories."))
    length(Set(zip(d.person,d.item,d.rater)))==d.n || throw(ArgumentError("Duplicate performance/criterion/rater rating; distinguish performances explicitly."))
    a=RI._allocation(d)
    a.complete_cells && a.connected || throw(ArgumentError("Requires observed rater/criterion cells and connected person-cell allocation; do not fill missing ratings with zero."))
    Target(d,prior,P,R,I,K,copy(d.person),copy(d.item),copy(d.rater),d.category.-1,
        Tuple(values(_prior(prior))),true,RI._helmert(P),RI._helmert(R),a)
end

"""Return allocation counts and the fixed scope; connectivity does not ensure halo identification."""
design(t::Target)=(;deepcopy(t.allocation)...,persons=t.P,raters=copy(t.data.rater_levels),
    criteria=copy(t.data.item_levels),categories=copy(t.data.category_levels),
    warning="Connectivity is a location-design screen. Equal or weak criterion profiles can leave class probabilities prior-driven; no sample-size or classification guarantee.")
function B._check_source_fixture_raw_vector(t::Target,q::AbstractVector)
    coordinates(t,q);nothing
end
function initial(t::Target)
    q=zeros(L.dimension(t));a,b,c,d,sd,e,f=t.H
    q[end-2]=log(a)-log(b);q[end-1]=log(c)-log(d);q[end]=log(e)-log(f);q
end

L.dimension(t::Target)=t.P+t.R-2+t.I*(t.K-1)+2+Int(t.halo)
L.capabilities(::Type{Target})=L.LogDensityOrder{1}()
softplus(x)=x>zero(x) ? x+log1p(exp(-x)) : log1p(exp(x))
function logadd(a,b)
    # Both exponential terms retain their derivative when the components tie.
    m=max(a,b)
    m+log(exp(a-m)+exp(b-m))
end

function coordinates(t::Target,q::AbstractVector{<:Real})
    length(q)==L.dimension(t) && all(isfinite,q) || throw(ArgumentError("invalid parameter vector"))
    a=t.P-1; b=a+t.R-1; c=b+t.I*(t.K-1)
    u=view(q,1:a); v=view(q,a+1:b)
    logt=view(q,c+1:c+2); precision=exp.(logt)
    all(x->isfinite(x) && x>0,precision) || throw(DomainError(logt,"nonfinite/zero precision"))
    theta=sqrt(t.P/(t.P-1))*exp(-logt[1]/2)*(t.Qp*u)
    severity=sqrt(t.R/(t.R-1))*exp(-logt[2]/2)*(t.Qr*v)
    all(isfinite,theta) && all(isfinite,severity) || throw(DomainError(q,"nonfinite derived location"))
    delta=reshape(view(q,b+1:c),t.I,t.K-1)
    logpi=t.halo ? -softplus(-q[end]) : oftype(q[1],-Inf)
    log1mpi=t.halo ? -softplus(q[end]) : zero(q[1])
    (;u,v,theta,severity,delta,logt,precision,logpi,log1mpi)
end

function logprior(t::Target,q::AbstractVector{<:Real},s=coordinates(t,q))
    a,b,c,d,sd,e,f=t.H
    lp=zero(q[1])
    for (v,lt) in ((s.u,s.logt[1]),(s.v,s.logt[2]))
        lp += -length(v)*log(2pi)/2-sum(abs2,v)/2
    end
    lp += -length(s.delta)*(log(2pi)/2+log(sd))-sum(abs2,s.delta./sd)/2
    # Gamma precision densities plus log-precision Jacobians, exactly once.
    lp += a*log(b)-SF.loggamma(a)+a*s.logt[1]-b*s.precision[1]
    lp += c*log(d)-SF.loggamma(c)+c*s.logt[2]-d*s.precision[2]
    t.halo && (lp += e*s.logpi+f*s.log1mpi-SF.logbeta(e,f))
    lp
end

function _category_logprobs!(row, location, steps)
    row[1] = zero(eltype(row))
    for k in 2:length(row)
        row[k] = row[k-1] + location - steps[k-1]
    end
    row .-= B._logsumexp(row)
    all(isfinite, row) || throw(DomainError(location, "nonfinite category log probabilities"))
    return row
end

function _class_rows!(ordinary, halo, t, s, average, n)
    location = s.theta[t.person[n]] - s.severity[t.rater[n]]
    _category_logprobs!(ordinary, location, view(s.delta, t.criterion[n], :))
    _category_logprobs!(halo, location, average)
    return nothing
end

function category_logprobs(t::Target,q::AbstractVector{<:Real},s=coordinates(t,q))
    n=length(t.score)
    ordinary=zeros(eltype(q),n,t.K); halo=similar(ordinary)
    average=vec(sum(s.delta;dims=1))/t.I
    for row in 1:n
        _class_rows!(view(ordinary,row,:), view(halo,row,:), t, s, average, row)
    end
    (;ordinary,halo)
end

function _rater_loglikelihoods(t, s, ell)
    t.halo || return ell[:,1]
    return [logadd(s.log1mpi + ell[r,1], s.logpi + ell[r,2]) for r in 1:t.R]
end

function components(t::Target,q::AbstractVector{<:Real})
    s=coordinates(t,q); probs=category_logprobs(t,q,s)
    ell=zeros(eltype(q),t.R,2)
    for n in eachindex(t.score)
        ell[t.rater[n],1]+=probs.ordinary[n,t.score[n]+1]
        ell[t.rater[n],2]+=probs.halo[n,t.score[n]+1]
    end
    group=_rater_loglikelihoods(t,s,ell)
    weights=t.halo ? [exp(s.logpi+ell[r,2]-group[r]) for r in 1:t.R] : zeros(eltype(q),t.R)
    (;probs,ell,group,weights,loglikelihood=sum(group))
end

function L.logdensity(t::Target,q::AbstractVector{<:Real})
    length(q)==L.dimension(t) || throw(DimensionMismatch("criterion-collapse coordinates"))
    all(isfinite,q) || return oftype(float(q[1]),-Inf)
    try
        s = coordinates(t,q)
        prior = logprior(t,q,s)
        ell = zeros(eltype(q), t.R, 2)
        ordinary = similar(q, t.K)
        halo = similar(ordinary)
        average = vec(sum(s.delta; dims=1)) / t.I
        for n in eachindex(t.score)
            _class_rows!(ordinary, halo, t, s, average, n)
            r, y = t.rater[n], t.score[n] + 1
            ell[r,1] += ordinary[y]
            ell[r,2] += halo[y]
        end
        lp = prior + sum(_rater_loglikelihoods(t,s,ell))
        isfinite(lp) ? lp : oftype(lp,-Inf)
    catch e
        e isa DomainError || rethrow()
        oftype(float(q[1]),-Inf)
    end
end


const SCHEMA="bayesianmgmfrm.criterion_collapse_samples.v1"
const SCHEMA_MASKED="bayesianmgmfrm.criterion_collapse_masked_samples.v1"
const SCOPE=(;family=:scalar_unit_slope_criterion_step_pcm,
    mechanism=:criterion_collapse,latent_class_unit=:rater_constant,
    prior=:exchangeable_sum_zero,acceptance=:experimental_engineering_only)
"""Machine-readable supported operations and scientific boundary."""
contract()=(;SCOPE...,backend=:advancedhmc,allocation=:complete_cells_connected_person_cell,
    operations=(:model,:design,:target_identity,:fit,:report,:category_report,:predictive_check,:posterior_predictive_check,:criteria,:loo_refit_plan,:pointwise_loglikelihood,:compare_models,:save_result,:load_result,:save_report,:load_report,:plot_classes,:plot_categories,:plot),
    scientific_acceptance=false)

struct MaskedTarget
    base::Target
    profile::Int
    heldout::Vector{Int}
    retained::Vector{Int}
    model::Symbol
    parent_target_identity::String
end

L.dimension(t::MaskedTarget)=L.dimension(t.base)
L.capabilities(::Type{MaskedTarget})=L.LogDensityOrder{1}()
function B._check_source_fixture_raw_vector(t::MaskedTarget,q::AbstractVector)
    coordinates(t.base,q);nothing
end
initial(t::MaskedTarget)=t.base.halo ? initial(t.base) : initial(Target((f===:halo ? true : getfield(t.base,f) for f in fieldnames(Target))...))[1:end-1]

function L.logdensity(t::MaskedTarget,q::AbstractVector{<:Real})
    length(q)==L.dimension(t) || throw(DimensionMismatch("masked criterion-collapse coordinates"))
    all(isfinite,q) || return oftype(float(q[1]),-Inf)
    try
        s=coordinates(t.base,q)
        probs=category_logprobs(t.base,q,s)
        lp=logprior(t.base,q,s)
        if t.model===:all_ordinary
            for n in t.retained
                lp+=probs.ordinary[n,t.base.score[n]+1]
            end
        else
            ell=zeros(eltype(q),t.base.R,2)
            for n in t.retained
                ell[t.base.rater[n],1]+=probs.ordinary[n,t.base.score[n]+1]
                ell[t.base.rater[n],2]+=probs.halo[n,t.base.score[n]+1]
            end
            for r in 1:t.base.R
                lp+=logadd(s.log1mpi+ell[r,1],s.logpi+ell[r,2])
            end
        end
        isfinite(lp) ? lp : oftype(lp,-Inf)
    catch e
        e isa DomainError || rethrow()
        oftype(float(q[1]),-Inf)
    end
end

include("criterion_collapse_gradient.jl")

function _masked_heldout_logprobs(t::MaskedTarget,draws::AbstractMatrix{<:Real})
    S=size(draws,1);out=zeros(Float64,S)
    for (j,q) in enumerate(eachrow(draws))
        probs=category_logprobs(t.base,q)
        if t.model===:all_ordinary
            out[j]=sum(probs.ordinary[n,t.base.score[n]+1] for n in t.heldout)
        else
            s=coordinates(t.base,q)
            r_h=t.base.rater[first(t.heldout)]
            ell_ret1=0.0;ell_ret2=0.0
            for n in t.retained
                t.base.rater[n]==r_h || continue
                ell_ret1+=probs.ordinary[n,t.base.score[n]+1]
                ell_ret2+=probs.halo[n,t.base.score[n]+1]
            end
            a=sum(probs.ordinary[n,t.base.score[n]+1] for n in t.heldout)
            b=sum(probs.halo[n,t.base.score[n]+1] for n in t.heldout)
            u=s.log1mpi+ell_ret1;v=s.logpi+ell_ret2
            norm_ret=logadd(u,v)
            out[j]=logadd(u-norm_ret+a,v-norm_ret+b)
        end
    end
    out
end

function _masked_draws(t::MaskedTarget,draws)
    b=t.base
    names=[["theta[$p]" for p in 1:b.P];["severity[$r]" for r in 1:b.R];
        ["delta[$i,$k]" for k in 1:b.K-1 for i in 1:b.I];"sigma_person";"sigma_rater";
        (t.model===:mixture ? ["pi"] : String[])]
    values=Matrix{Float64}(undef,size(draws,1),length(names))
    for (j,q) in enumerate(eachrow(draws))
        s=coordinates(b,q)
        row=[collect(s.theta);collect(s.severity);vec(Matrix(s.delta));inv.(sqrt.(s.precision))]
        t.model===:mixture && push!(row,exp(s.logpi))
        values[j,:]=row
    end
    (;names,values,fixed=Set{String}())
end

_masked_target_record(t::MaskedTarget)=(;parent_target=_target_record(Target((f===:halo ? true : getfield(t.base,f) for f in fieldnames(Target))...)),
    parent_target_identity=t.parent_target_identity,profile=t.profile,heldout=copy(t.heldout),retained=copy(t.retained),model=t.model)
target_identity(t::MaskedTarget)=B._cache_hash(_masked_target_record(t))

function _restore_masked_target(rec)
    keys(rec)==(:parent_target,:parent_target_identity,:profile,:heldout,:retained,:model) ||
        throw(ArgumentError("Unknown masked criterion-collapse target record."))
    full=_restore_target(rec.parent_target)
    B._cache_hash(rec.parent_target)==rec.parent_target_identity ||
        throw(ArgumentError("Masked parent target checksum mismatch."))
    rec.model in (:mixture,:all_ordinary) || throw(ArgumentError("Invalid masked model branch."))
    base=rec.model===:mixture ? full : Target((f===:halo ? false : getfield(full,f) for f in fieldnames(Target))...)
    MaskedTarget(base,Int(rec.profile),Int.(rec.heldout),Int.(rec.retained),Symbol(rec.model),String(rec.parent_target_identity))
end

function fit(target::MaskedTarget;ndraws::Int,warmup::Int,chains::Int,seed,
        target_accept::Union{Nothing,Real}=nothing,adapt_delta::Union{Nothing,Real}=nothing,
        max_depth::Union{Nothing,Int}=nothing,max_treedepth::Union{Nothing,Int}=nothing,
        step_size=.03,init_jitter=.1,ad_backend::Symbol=:analytic,
        progress::Union{Bool,B.SamplingProgress}=false,chain_execution::Symbol=:serial,max_parallel_chains::Int=chains)
    ta_res,md_res=B._resolve_stan_nuts_aliases(;target_accept,adapt_delta,default_target_accept=.9,
        max_depth,max_treedepth,default_max_depth=10,caller="fit",backend=:advancedhmc)
    target_accept=ta_res;max_depth=md_res
    rec=_masked_target_record(target)
    mt=_restore_masked_target(rec)
    run=B._run_generalized_candidate_advancedhmc(mt,initial(mt);ndraws,warmup,chains,seed,
        target_accept,max_depth,step_size,init_jitter,ad_backend,record_warmup=true,
        progress,chain_execution,max_parallel_chains)
    body=(;schema=SCHEMA_MASKED,target=rec,target_identity=B._cache_hash(rec),scope=SCOPE,run)
    result=merge(body,(;content_hash=B._cache_hash(body)))
    _restore_masked(result);result
end

function _restore_masked(result)
    result isa NamedTuple && keys(result)==(:schema,:target,:target_identity,:scope,:run,:content_hash) &&
        result.schema==SCHEMA_MASKED && result.scope==SCOPE || throw(ArgumentError("Unknown masked criterion-collapse sample record."))
    B._cache_hash(Base.structdiff(result,(;content_hash=nothing)))==result.content_hash ||
        throw(ArgumentError("Masked criterion-collapse sample checksum mismatch."))
    B._cache_hash(result.target)==result.target_identity ||
        throw(ArgumentError("Masked criterion-collapse target checksum mismatch."))
    mt=_restore_masked_target(result.target);B._check_generalized_sample_run(mt,result.run)
    run=result.run
    length(run.warmup_stats)==run.controls.chains*run.controls.warmup ||
        throw(ArgumentError("Incomplete masked warmup record."))
    B._warmup_diagnostic_rows(run.warmup_stats,run.controls,run.backend)
    mt
end
function save_masked_result(path,result)
    _restore_masked(result);B._save_serialized_record(path,result;overwrite=false)
end
function load_masked_result(path)
    result=open(deserialize,path);_restore_masked(result);result
end
_target_record(t)=(;table=RI._table(t.data),categories=copy(t.data.category_levels),prior=_prior(t.prior))
"""Fingerprint the model's data, categories and prior to check a saved result's target."""
target_identity(t::Target)=B._cache_hash(_target_record(t))
function _restore_target(record)
    keys(record)==(:table,:categories,:prior) || throw(ArgumentError("Unknown criterion-collapse target record."))
    d=B.FacetData(record.table;person=:person,item=:item,rater=:rater,score=:score,category_levels=record.categories)
    model(d;prior=Prior(;record.prior...))
end

"""Fit with Julia NUTS; explicit counts and seed, full sampler and warmup telemetry."""
function fit(target::Target;ndraws::Int,warmup::Int,chains::Int,seed,
        target_accept::Union{Nothing,Real}=nothing,adapt_delta::Union{Nothing,Real}=nothing,
        max_depth::Union{Nothing,Int}=nothing,max_treedepth::Union{Nothing,Int}=nothing,
        step_size=.03,init_jitter=.1,ad_backend::Symbol=:analytic,
        progress::Union{Bool,B.SamplingProgress}=false,chain_execution::Symbol=:serial,max_parallel_chains::Int=chains)
    ta_res,md_res=B._resolve_stan_nuts_aliases(;target_accept,adapt_delta,default_target_accept=.9,
        max_depth,max_treedepth,default_max_depth=10,caller="fit",backend=:advancedhmc)
    target_accept=ta_res;max_depth=md_res
    t=_restore_target(_target_record(target))
    run=B._run_generalized_candidate_advancedhmc(t,initial(t);ndraws,warmup,chains,seed,
        target_accept,max_depth,step_size,init_jitter,ad_backend,record_warmup=true,
        progress,chain_execution,max_parallel_chains)
    record=_target_record(t)
    body=(;schema=SCHEMA,target=record,target_identity=B._cache_hash(record),scope=SCOPE,run)
    result=merge(body,(;content_hash=B._cache_hash(body)))
    _restore(result);result
end
function _restore(result)
    result isa NamedTuple && keys(result)==(:schema,:target,:target_identity,:scope,:run,:content_hash) &&
        result.schema==SCHEMA && result.scope==SCOPE || throw(ArgumentError("Unknown criterion-collapse sample record."))
    B._cache_hash(Base.structdiff(result,(;content_hash=nothing)))==result.content_hash ||
        throw(ArgumentError("Criterion-collapse sample checksum mismatch."))
    B._cache_hash(result.target)==result.target_identity || throw(ArgumentError("Criterion-collapse target checksum mismatch."))
    t=_restore_target(result.target);B._check_generalized_sample_run(t,result.run)
    run=result.run
    length(run.warmup_stats)==run.controls.chains*run.controls.warmup ||
        throw(ArgumentError("Incomplete warmup record."))
    B._warmup_diagnostic_rows(run.warmup_stats,run.controls,run.backend)
    t
end
"""Save without overwrite. Native samples require their original source and environment."""
function save_result(path,result)
    _restore(result);B._save_serialized_record(path,result;overwrite=false)
end
"""Read a trusted native file and validate its target, hashes and every retained density."""
function load_result(path)
    result=open(deserialize,path);_restore(result);result
end
"""Save a computed JSON report, preserving nonfinite warnings; this is not a draw interchange."""
function save_report(path,report)
    hasproperty(report,:kind) && _operation_report_check(report)
    ispath(path) && throw(ArgumentError("Preserve existing report: $path"))
    open(path,"w") do io
        JSON3.write(io,(;schema="bayesianmgmfrm.criterion_collapse_report.v1",data=RI._jsonsafe(report)))
    end
    path
end


include("criterion_collapse_reports.jl")
include("criterion_collapse_prediction.jl")
include("criterion_collapse_loo.jl")
include("criterion_collapse_plots.jl")
end
