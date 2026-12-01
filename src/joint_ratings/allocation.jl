using LinearAlgebra: qr, rank
using SparseArrays: sparse

# Count cross-criterion pairs without constructing a ratings-by-ratings matrix.
# For each person or response, each criterion-1 row pairs with every criterion-2 row.
cross_criterion_pairs(counts) = sum(counts[:, 1] .* counts[:, 2])

function allocation_counts(base)
    people = zeros(Int, length(base.levels.person), 2)
    responses = zeros(Int, length(base.levels.response_id), 2)
    event_rows = Dict{String,Int}()
    paired_people = Set{Int}()
    raters_by_response = [Set{Int}() for _ in axes(responses, 1)]
    paired_raters = Set{Int}()
    for (i, row) in enumerate(base.data.rows)
        person = base.indices.person[i]
        response = base.indices.response_id[i]
        criterion = base.indices.criterion[i]
        people[person, criterion] += 1
        responses[response, criterion] += 1
        # The constructor guarantees one response and rater per event and
        # at most one row per criterion. The second row completes the pair.
        rows_in_event = get(event_rows, row.rating_event_id, 0) + 1
        event_rows[row.rating_event_id] = rows_in_event
        if rows_in_event == 2
            rater = base.indices.rater[i]
            push!(paired_people, person)
            push!(paired_raters, rater)
            push!(raters_by_response[response], rater)
        end
    end
    within = cross_criterion_pairs(responses)
    across = cross_criterion_pairs(people) - within
    # Count direct replication for each criterion in the estimated-person-SD
    # model by subtracting pairs that share the same response.
    same_criterion_across = [sum(n -> binomial(n, 2), people[:, c]) -
                             sum(n -> binomial(n, 2), responses[:, c]) for c in 1:2]
    return (; cross_response_pairs=across, within_response_pairs=within,
        same_criterion_cross_response_pairs=same_criterion_across,
        complete_events=count(==(2), values(event_rows)), singleton_events=count(==(1), values(event_rows)),
        people_with_pairs=length(paired_people), raters_with_pairs=length(paired_raters),
        responses_with_pairs=count(!isempty, raters_by_response),
        responses_paired_by_multiple_raters=count(raters -> length(raters) >= 2, raters_by_response))
end

# Within a criterion, a task effect or a declared predictor can coincide with a
# person or rater effect. Ask how many contrasts the two facets add after adjustment.
function contrast_rank(base, criterion)
    rows = findall(==(criterion), base.indices.criterion)
    indicator(facet) = sparse(1:length(rows), base.indices[facet][rows], ones(length(rows)),
                              length(rows), length(base.levels[facet]))
    predictors = base.X[rows, :]
    for column in eachcol(predictors)
        scale = maximum(abs, column)
        iszero(scale) || (column ./= scale)
    end
    nuisance = hcat(indicator(:task), sparse(predictors))
    augmented = hcat(nuisance, indicator(:person), indicator(:rater))
    observed = rank(qr(augmented)) - rank(qr(nuisance))
    expected = length(base.levels.person) - 1 + length(base.levels.rater) - 1
    return (; criterion=base.levels.criterion[criterion], observed, expected)
end

function paired_design(base, operation)
    counts = allocation_counts(base)
    ranks = [contrast_rank(base, c) for c in 1:2]
    reasons = Symbol[]
    # In the static PCM the determinant for the person and response
    # cross-covariance components is 4 * across * within.
    counts.cross_response_pairs == 0 && push!(reasons, :no_cross_response_pairs)
    counts.within_response_pairs == 0 && push!(reasons, :no_within_response_pairs)
    covariance_alias = !isempty(reasons)
    if operation === :event_log_odds_ratio
        # With one response per person, the two latent effects always enter
        # as their sum, even for a complete ordinal table. Otherwise a
        # singleton's marginal likelihood can depend on both latent traits.
        # An absent type of observed pair alone does not prove an ordinal alias.
        covariance_alias = length(base.levels.response_id) == length(base.levels.person)
        if any(iszero, counts.same_criterion_cross_response_pairs)
            push!(reasons, :no_within_criterion_response_replication)
        end
        if counts.complete_events == 0
            push!(reasons, :no_complete_events)
        else
            counts.people_with_pairs < 2 && push!(reasons, :complete_pairs_on_fewer_than_two_people)
            counts.raters_with_pairs < 2 && push!(reasons, :complete_pairs_from_fewer_than_two_raters)
            counts.responses_paired_by_multiple_raters == 0 && push!(reasons, :no_response_paired_by_multiple_raters)
        end
    end
    any(r -> r.observed < r.expected, ranks) && push!(reasons, :aliased_person_or_rater_contrasts)
    passed = isempty(reasons)
    regime = (; operation, status=passed ? :domain_scoped : :experimental, passed, reasons)
    # Failure of a conservative scope condition alone does not prove nonidentification.
    return (; passed, identified=covariance_alias ? false : missing,
        allocation=merge(counts, (; within_criterion_ranks=ranks)), domain_scoped_regime=regime)
end
