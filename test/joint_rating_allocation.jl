module PairedRatingAllocationTests
using Test, BayesianMGMFRM
const J = BayesianMGMFRM.Models.JointRatings
const S = J.S
include("joint_ratings_fixture.jl")

function models(rows, fixture)
    ordinal_prior = merge(Base.structdiff(fixture.prior, (; beta_sd=nothing)),
        (; intercept_sd=1.5, person_log_sd_mean=log(.5), person_log_sd_sd=.5, lambda_sd=.5))
    criteria = fixture.data.criteria
    return J.model(rows; criteria, prior=fixture.prior), J.OrdinalAssociation.model(rows; criteria, prior=ordinal_prior)
end

@testset "Which paired-rating quantities can this allocation support?" begin
    fixture = static_fixture(; K=4, predictors=false)
    rows = fixture.data.rows
    crossed, ordinal = models(rows, fixture)
    allocation = validate_design(crossed)
    @test allocation.passed && validate_design(ordinal).passed
    @test ismissing(allocation.identified) # The screen does not certify the entire model.
    @test J.contract(crossed).domain_scoped_regime.operation == :within_criterion_contrast
    @test J.OrdinalAssociation.contract(ordinal).domain_scoped_regime.operation == :event_log_odds_ratio

    # An independent, direct enumeration gives the reference counts for this small table.
    pairs = [(a, b) for a in rows for b in rows if a.criterion == "a" && b.criterion == "b" && a.person == b.person]
    @test allocation.allocation.cross_response_pairs == count(p -> p[1].response_id != p[2].response_id, pairs)
    @test allocation.allocation.within_response_pairs == count(p -> p[1].response_id == p[2].response_id, pairs)

    one_response = filter(r -> r.task == (r.person == "p2" ? "t2" : "t1"), rows)
    for target in models(one_response, fixture)
        audit = validate_design(target)
        @test !audit.passed && audit.identified === false
        @test :no_cross_response_pairs in audit.domain_scoped_regime.reasons
    end
    repeated = [merge(r, (; observation_id="$(r.observation_id)-$j",
                            rating_event_id="$(r.rating_event_id)-$j")) for r in one_response for j in 1:3]
    joint_repeated, _ = models(repeated, fixture)
    @test validate_design(joint_repeated).allocation.cross_response_pairs == 0

    # Both criteria are observed on each response, but in separate assessments.
    split = [merge(r, (;rating_event_id=r.rating_event_id * r.criterion)) for r in rows]
    joint_split, ordinal_split = models(split, fixture)
    @test validate_design(joint_split).passed
    @test validate_design(ordinal_split).allocation.complete_events == 0
    @test :no_complete_events in validate_design(ordinal_split).domain_scoped_regime.reasons

    # A single rater supplies all complete pairs. Singleton scores still enter the likelihood.
    concentrated = [r.rater == "r1" ? r : merge(r, (;rating_event_id=r.rating_event_id * r.criterion)) for r in rows]
    _, ordinal_one_rater = models(concentrated, fixture)
    audit = validate_design(ordinal_one_rater)
    @test audit.allocation.complete_events > 0
    @test audit.allocation.raters_with_pairs == 1
    @test !audit.passed
    second_trait_once = filter(r -> r.criterion == "a" || r.task == "t1", rows)
    _, ordinal_unreplicated = models(second_trait_once, fixture)
    audit = validate_design(ordinal_unreplicated)
    @test :no_within_criterion_response_replication in audit.domain_scoped_regime.reasons
    @test ismissing(audit.identified)

    # Each person supplies both criteria but never on the same recording.
    no_overlap = [merge(r, (;response_id=r.response_id * r.criterion,
                              rating_event_id=r.rating_event_id * r.criterion)) for r in rows]
    joint_no_overlap, ordinal_no_overlap = models(no_overlap, fixture)
    for target in (joint_no_overlap, ordinal_no_overlap)
        @test :no_within_response_pairs in validate_design(target).domain_scoped_regime.reasons
    end
    @test validate_design(joint_no_overlap).identified === false
    @test ismissing(validate_design(ordinal_no_overlap).identified)
    # Rater and person are perfectly confounded despite two responses per person.
    confounded = filter(r -> last(r.rater) == last(r.person), rows)
    joint_confounded, _ = models(confounded, fixture)
    @test :aliased_person_or_rater_contrasts in validate_design(joint_confounded).domain_scoped_regime.reasons
    predictor_rows = [merge(r, (; first_person=Float64(r.person == "p1"))) for r in rows]
    predictor_target = J.model(predictor_rows; criteria=fixture.data.criteria,
        prior=merge(fixture.prior, (; beta_sd=(1.,))), predictor_columns=(:first_person,))
    @test :aliased_person_or_rater_contrasts in validate_design(predictor_target).domain_scoped_regime.reasons
    reordered, _ = models(reverse(rows), fixture)
    @test validate_design(reordered).allocation == allocation.allocation
end

include("../examples/star_association.jl")
@testset "Star overlap counts distinct raters and entities" begin
    input = StarAssociationExample.inputs()
    @test validate_design(input.spec).overlap ==
        (; distinct_assignments=12, entities_with_multiple_raters=4, raters_with_multiple_entities=3)

    # Two assessments of each entity by its own rater give no cross-rater replication.
    rows = [merge(row, (; observation_id="$(row.observation_id)-$occasion",
                          rating_event_id="$(row.rating_event_id)-$occasion"))
            for row in input.rows for occasion in 1:2 if last(row.entity) == last(row.rater)]
    model = BayesianMGMFRM.Models.joint_rating_spec(rows; criteria=input.criterion_specs,
        prior=input.prior, association=:star, root_criterion="overall")
    audit = validate_design(model)
    @test audit.n_events == 6
    @test audit.overlap == (; distinct_assignments=3, entities_with_multiple_raters=0, raters_with_multiple_entities=0)
    @test :no_entity_with_multiple_raters in audit.advisories
    @test :no_rater_with_multiple_entities in audit.advisories
end
end
