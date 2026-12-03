# Regression checks for the readable-method harness; run after the plain R experiment.
file <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1L])
root <- dirname(dirname(normalizePath(file)))
owner <- file.path(root, "experiments/exp_plain_000_r")
for (path in c("shared/plain/inputs.R", "experiments/exp_plain_000_r/src/utils/args.R",
               "experiments/exp_plain_000_r/src/modules/measure.R")) source(file.path(root, path))

fails_with <- function(code, text) {
  error <- tryCatch({ force(code); NULL }, error = identity)
  stopifnot(inherits(error, "error"), grepl(text, conditionMessage(error), fixed = TRUE))
}

artifact <- plain_validate_inputs(root)
stopifnot(nrow(plain_case_specs()) == 9L, identical(plain_args("--rounds=9")$rounds, 9L))
fails_with(plain_args("--rounds=1.5"), "1.5")
fails_with(plain_args("--sizes=100.1"), "100.1")
fails_with(plain_args("--sizes=100,100"), "100,100")
fails_with(plain_args("--unknown"), "--unknown")
fails_with(plain_args(c("--checks-only", "--memory-only")), "choose only one")
fails_with(plain_comparison(c(1, NaN), c(1, 2), "nonfinite-case"), "nonfinite-case")
fails_with(plain_comparison(c(1, 2), c(1, 3), "wrong-case"), "wrong-case")

input <- plain_read_input(file.path(artifact, "checks/d1-n100-deg2"))
methods <- plain_methods(owner)
values <- lapply(methods, function(method) method(input$x, input$queries,
  input$spec$span, input$spec$degree, input$spec$cell))
stopifnot(identical(values$full, values$one_predictor))
for (name in names(values)) {
  checked <- plain_comparison(values[[name]], input$expected, name)
  stopifnot(checked$max_abs_error < 3e-15, !checked$bitwise_equal)
}
stopifnot(plain_array_row("full", input)$local_matrix_bytes == 1200,
          plain_array_row("one_predictor", input)$blend_matrix_bytes == 32)
traced <- plain_memory_call(methods$full, input, "fixture allocation trace", tempdir())
stopifnot(traced$memory_method == "rprofmem_total", traced$total_allocated_bytes > 1200,
          traced$allocation_events > 1L, traced$max_abs_error < 3e-15, !traced$bitwise_equal)

profile <- file.path(owner, ".results/profile/run.Rprof")
before <- file.info(profile)$mtime
source(file.path(owner, "run.R"))
stopifnot(identical(before, file.info(profile)$mtime))
message("plain R harness: frozen inputs, numerical checks, allocation trace, arguments and source safety passed")
