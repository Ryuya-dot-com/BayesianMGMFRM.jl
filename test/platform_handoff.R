library(BayesianMGMFRM)

directory <- commandArgs(trailingOnly = TRUE)[[1L]]
expected <- jsonlite::read_json(file.path(directory, "platform-contrast.json"))
saved <- read_handoff_mgmfrm(file.path(directory, "platform-handoff.json"),
                             expected_sha256 = expected$sha256)
result <- contrast_mgmfrm(saved, facet = "rater", a = "R2", b = "R1", level = 0.90)
fields <- c("estimate", "lower", "upper")
stopifnot(
  all(fields %in% names(result)), all(fields %in% names(expected)),
  all(is.finite(unlist(result[fields]))),
  all(c("R1", "R2") %in% saved$ids$rater),
  isTRUE(saved$metadata$handoff_verification$bundle_sha256_verified),
  identical(saved$metadata$qualification$qualified, expected$qualified),
  max(abs(unlist(result[fields]) - unlist(expected[fields]))) < 1e-12,
  is.null(getFromNamespace("pkgLocal", "JuliaConnectoR")$con)
)
cat("Verified Julia-to-R handoff, qualification and R2 minus R1 interval offline.\n")
