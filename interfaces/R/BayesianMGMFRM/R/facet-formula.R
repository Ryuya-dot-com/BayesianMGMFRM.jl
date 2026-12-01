# Read the term structure only. The Julia model supplies the category design
# matrix, location constraints and contrasts, independent of R's factor coding.
.facet_formula <- function(formula, group) {
  column <- function(x) is.symbol(x) && !identical(x, quote(.))
  valid <- function(x) {
    if (column(x)) return(TRUE)
    if (!is.call(x)) return(FALSE)
    if (identical(x[[1L]], quote(`(`)) && length(x) == 2L) return(valid(x[[2L]]))
    if (length(x) != 3L) return(FALSE)
    if (identical(x[[1L]], quote(`+`))) return(valid(x[[2L]]) && valid(x[[3L]]))
    (identical(x[[1L]], quote(`:`)) || identical(x[[1L]], quote(`*`))) &&
      column(x[[2L]]) && column(x[[3L]]) && !identical(x[[2L]], x[[3L]])
  }
  if (length(formula) != 2L || !valid(formula[[2L]]))
    stop("Use a one-sided facets formula with column names, +, and two-column : or * terms.")
  terms <- stats::terms(formula, keep.order = TRUE)
  columns <- vapply(as.list(attr(terms, "variables"))[-1L], as.character, character(1L))
  incidence <- attr(terms, "factors")
  members <- lapply(seq_len(ncol(incidence)), function(i) columns[incidence[, i] != 0L])
  facets <- setdiff(unlist(members[lengths(members) == 1L], use.names = FALSE), group)
  pairs <- members[lengths(members) == 2L]
  if (!length(facets) || any(!unlist(pairs, use.names = FALSE) %in% c(facets, group)))
    stop("Include each measurement facet as a main effect and declare a population group with group =.")
  if (any(!grepl("^[^][,=]+$", facets)))
    stop("Facet role names containing brackets, commas or equals signs need an explicit column mapping.")
  grouped <- vapply(pairs, function(pair) any(pair %in% group), logical(1L))
  if (sum(grouped) > 1L) stop("The R group model accepts one facet-by-group interaction.")
  list(facets = facets, pairs = pairs[!grouped],
       dff = if (any(grouped)) setdiff(pairs[grouped][[1L]], group))
}
