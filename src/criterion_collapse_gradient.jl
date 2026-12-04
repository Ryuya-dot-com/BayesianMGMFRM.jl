# For step j the score is P(Y ≥ j) − 1[y ≥ j]. Its negative sum is the
# location score. Each judge's component weight uses all retained rows.
@inline function _pcm_row_score!(p, step_scores, steps, eta, y)
    p[1] = zero(eta)
    @inbounds for j in eachindex(steps)
        p[j+1] = p[j] + eta - steps[j]
    end
    shift = maximum(p)
    observed = p[y+1] - shift
    total = zero(eta)
    @inbounds for k in eachindex(p)
        p[k] = exp(p[k] - shift)
        total += p[k]
    end
    tail = zero(eta)
    location_score = zero(eta)
    @inbounds for j in length(steps):-1:1
        tail += p[j+1]
        score = tail / total - (y >= j)
        step_scores[j] += score
        location_score -= score
    end
    return observed - log(total), location_score
end

function _gradient_workspace(t, T, n)
    k=t.K-1
    (;ell=zeros(T,2,t.R), ordinary_steps=zeros(T,k,t.I,t.R), common_steps=zeros(T,k,t.R),
        locations=zeros(T,2,n), p=zeros(T,t.K), gtheta=zeros(T,t.P), gseverity=zeros(T,t.R),
        w0=ones(T,t.R), w1=zeros(T,t.R))
end

function _density_gradient(t, q, retained, workspace=nothing)
    length(q) == L.dimension(t) || throw(DimensionMismatch("criterion-collapse coordinates"))
    invalid() = (oftype(float(q[1]), -Inf), fill(oftype(float(q[1]), NaN), length(q)))
    all(isfinite, q) || return invalid()
    s = try
        coordinates(t, q)
    catch err
        err isa DomainError || rethrow()
        return invalid()
    end
    lp = logprior(t, q, s)
    T = eltype(s.theta)
    steps = t.K - 1
    average = vec(mean(s.delta; dims=1))
    work = isnothing(workspace) ? _gradient_workspace(t,T,length(retained)) : workspace
    (;ell,ordinary_steps,common_steps,locations,p,gtheta,gseverity,w0,w1) = work
    for a in (ell,ordinary_steps,common_steps,gtheta,gseverity)
        fill!(a,zero(T))
    end
    for (j, n) in enumerate(retained)
        r, i = t.rater[n], t.criterion[n]
        eta = s.theta[t.person[n]] - s.severity[r]
        logp, locations[1,j] = _pcm_row_score!(p, view(ordinary_steps,:,i,r),
            view(s.delta,i,:), eta, t.score[n])
        ell[1,r] += logp
        if t.halo
            logp, locations[2,j] = _pcm_row_score!(p, view(common_steps,:,r), average, eta, t.score[n])
            ell[2,r] += logp
        end
    end
    delta_score = -s.delta ./ t.prior.step_sd^2
    for r in 1:t.R
        if t.halo
            a, b = s.log1mpi + ell[1,r], s.logpi + ell[2,r]
            lp += logadd(a,b)
            w0[r], w1[r] = exp(-softplus(b-a)), exp(-softplus(a-b))
        else
            lp += ell[1,r]
        end
        for k in 1:steps, i in 1:t.I
            delta_score[i,k] += w0[r]*ordinary_steps[k,i,r] + w1[r]*common_steps[k,r]/t.I
        end
    end
    for (j, n) in enumerate(retained)
        r = t.rater[n]
        score = w0[r]*locations[1,j] + w1[r]*locations[2,j]
        gtheta[t.person[n]] += score
        gseverity[r] -= score
    end
    gradient = similar(s.theta, length(q))
    first_step = t.P + t.R - 1
    gradient[1:t.P-1] = sqrt(t.P/(t.P-1)) * exp(-s.logt[1]/2) * (t.Qp' * gtheta) - s.u
    gradient[t.P:first_step-1] = sqrt(t.R/(t.R-1)) * exp(-s.logt[2]/2) * (t.Qr' * gseverity) - s.v
    scale = first_step + length(delta_score)
    gradient[first_step:scale-1] = vec(delta_score)
    gradient[scale] = t.H[1] - t.H[2]*s.precision[1] - dot(gtheta,s.theta)/2
    gradient[scale+1] = t.H[3] - t.H[4]*s.precision[2] - dot(gseverity,s.severity)/2
    if t.halo
        gradient[end] = t.H[6]*exp(s.log1mpi) - t.H[7]*exp(s.logpi) +
            sum(w1 .* exp(s.log1mpi) .- w0 .* exp(s.logpi))
    end
    isfinite(lp) && all(isfinite, gradient) || return invalid()
    return lp, gradient
end

L.logdensity_and_gradient(t::Target, q::AbstractVector{<:Real}) =
    _density_gradient(t, q, eachindex(t.score))
L.logdensity_and_gradient(t::MaskedTarget, q::AbstractVector{<:Real}) =
    _density_gradient(t.base, q, t.retained)

# The NUTS runner prepares a separate adapter for each chain. Only that
# adapter reuses scratch arrays. Each gradient returned to NUTS owns its data.
struct _ChainGradient{T,B,R,W}
    target::T
    base::B
    rows::R
    workspace::W
end
L.dimension(t::_ChainGradient)=L.dimension(t.target)
L.capabilities(::Type{<:_ChainGradient})=L.LogDensityOrder{1}()
L.logdensity(t::_ChainGradient,q::AbstractVector)=L.logdensity(t.target,q)
L.logdensity_and_gradient(t::_ChainGradient,q::AbstractVector)=
    _density_gradient(t.base,q,t.rows,t.workspace)
function B._logdensity_gradient_target(t::Union{Target,MaskedTarget},q::AbstractVector,backend::Symbol)
    if backend===:analytic && eltype(q)===Float64
        base,rows = t isa MaskedTarget ? (t.base,t.retained) : (t,eachindex(t.score))
        prepared = _ChainGradient(t,base,rows,_gradient_workspace(base,Float64,length(rows)))
        return B._logdensity_gradient_target(prepared,q,backend)
    end
    invoke(B._logdensity_gradient_target,Tuple{Any,AbstractVector,Symbol},t,q,backend)
end
