library(BayesianMGMFRM)

parse_facets <- getFromNamespace(".facet_formula", "BayesianMGMFRM")
design <- parse_facets(~ Rater + Task + Rater:Group, "Group")
stopifnot(identical(design, list(facets = c("Rater", "Task"), pairs = list(), dff = "Rater")),
          identical(design, parse_facets(~ Rater + Task + Group:Rater + Group, "Group")))
crossed <- parse_facets(~ `Scoring judge` * Task, NULL)
stopifnot(identical(crossed$facets, c("Scoring judge", "Task")),
          identical(crossed$pairs, list(c("Scoring judge", "Task"))), is.null(crossed$dff))

data <- read.csv(system.file("extdata", "ratings.csv", package = "BayesianMGMFRM"))
names(data) <- c("Speaker", "Task", "Rater", "Score")
data$Group <- ifelse(as.integer(sub("P", "", data$Speaker)) %% 2L, "A", "B")
call_fit <- function(facets, ...) {
  fit_mgmfrm(data, 0:3, person = "Speaker", score = "Score", steps = "global",
             facets = facets, ...)
}
expect_error <- function(expr, message) {
  error <- tryCatch(expr, error = identity)
  stopifnot(inherits(error, "error"), grepl(message, conditionMessage(error), fixed = TRUE))
}
for (f in list(Score ~ Rater, ~ ., ~ Rater - 1, ~ log(Task), ~ (1 | Rater), ~ Rater:Task:Group))
  expect_error(call_fit(f), "one-sided facets formula")
expect_error(call_fit(~ Rater + Rater:Group), "as a main effect")
expect_error(call_fit(~ Rater + Unknown), "distinct existing rating columns")
expect_error(call_fit(~ Rater*Group + Task*Group, group = "Group"), "one facet-by-group")
expect_error(call_fit(~ Rater*Task), "positive interaction_sd")
expect_error(call_fit(~ Rater*Task, interaction_sd = Inf), "positive interaction_sd")
expect_error(call_fit(~ Rater*Task, method = "mmle", interaction_sd = 1), "only to Bayesian")
expect_error(call_fit(~ Rater + Task + Rater:Group, group = "Group", dff = "Task"), "conflicts")
expect_error(call_fit(~ Rater + Task, model = "mgmfrm"), "one-dimensional MFRM")

if (nzchar(Sys.getenv("BAYESIANMGMFRM_R_CHECK_SOURCE"))) {
  setup_mgmfrm(project = Sys.getenv("BAYESIANMGMFRM_FORMULA_PROJECT", tempfile("formula-project-")),
               source_dir = Sys.getenv("BAYESIANMGMFRM_R_CHECK_SOURCE"))
  formula_fit <- call_fit(~ Rater + Task + Rater:Group, group = "Group",
                          method = "mmle", group_equal_sd = TRUE)
  named_fit <- call_fit(c(Rater = "Rater", Task = "Task"), group = "Group", dff = "Rater",
                        method = "mmle", group_equal_sd = TRUE)
  group_difference <- function(f) contrast_mgmfrm(f, facet = "group", a = "B", b = "A")
  stopifnot(identical(formula_fit$ids, named_fit$ids),
            identical(formula_fit$parameter_labels, named_fit$parameter_labels),
            identical(formula_fit$estimates, named_fit$estimates),
            identical(vcov(formula_fit), vcov(named_fit)),
            identical(group_difference(formula_fit), group_difference(named_fit)))

  # At a nonzero point compare the translated terms with the native Julia specification.
  design <- parse_facets(~ Rater * Task + Rater:Group, "Group")
  parity <- JuliaConnectoR::juliaLet('
    bridge = Main.MGMFRMRBridge
    B = bridge.BayesianMGMFRM
    D = B.Distributions
    rows = [(p,r,t) for p in 1:6 for r in 1:3 for t in 1:2]
    person = first.(rows)
    table = (;person, Rater=getindex.(rows,2), Task=last.(rows), score=mod.(sum.(rows),4))
    groups = repeat([1,2], 3)
    finite = bridge._facet_interaction_terms(pairs, "nuts", 0.7)
    pop, args = bridge._build_roster_and_dff(person, groups[person], "nuts", true,
        "lognormal", dff, "doubly_centered", Int[], finite)
    native_pop = (; roster=(;person=collect(1:6), group=groups), person=:person,
        group=:group, reference=1, coefficient_prior=D.Normal(0,2.5),
        sd_prior=D.LogNormal(0,0.5), equal_sd=true)
    native_dff = D.truncated(D.LocationScale(0.0,0.5,D.TDist(4.0)),0,Inf)
    make(pop, terms) = B.mfrm_spec(table; person=:person, score=:score,
        facets=(Rater=:Rater, Task=:Task), steps=:global, category_levels=0:3,
        prior_sd=(facets=(Rater=1.0, Task=1.0), step=1.0), population=pop, interactions=terms)
    a = make(pop, args.interactions)
    b = make(native_pop, ((:Rater,:Task) => 0.7, (:Rater,:group) => native_dff))
    q = 0.3 .* sin.(1:a.dimension)
    A = B.AdditiveFacets
    [maximum(abs, exp.(A.logprobs(a,q)) - exp.(A.logprobs(b,q))),
     abs(A.logprior(a,q) - A.logprior(b,q))]
  ', pairs = unlist(design$pairs, use.names = FALSE), dff = design$dff)
  stopifnot(length(parity) == 2L, all(parity == 0))

  # Check the finite interaction through both engines, including the combined DFF path.
  finite <- call_fit(~ Rater * Task, method = "mmle")
  both <- call_fit(~ Rater * Task + Rater:Group, group = "Group", interaction_sd = 0.7,
                   group_equal_sd = TRUE, dff_mode = "split_rater", dff_focal = "R1",
                   chains = 2L, warmup = 25L, draws = 25L)
  expected <- "interaction[Rater,Task][R1,I1]"
  stopifnot(expected %in% unname(finite$parameter_labels),
            expected %in% unname(both$parameter_labels),
            "focal_dff[Rater=R1,group=B]" %in% unname(both$parameter_labels))
  saved <- tempfile(fileext = ".rds")
  saveRDS(formula_fit, saved)
  stopifnot(identical(group_difference(readRDS(saved)), group_difference(formula_fit)))
}
