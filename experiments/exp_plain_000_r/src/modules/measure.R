# Measurement and audit for the unchanged readable R methods; source() defines only.
plain_methods <- function(owner) {
  paths <- c(full = "method.R", one_predictor = "one-predictor.R")
  lapply(paths, function(path) {
    env <- new.env(parent = baseenv())
    sys.source(file.path(owner, "src", path), env)
    env$loess_se_norm
  })
}

# Keep numerical agreement and exact identity separate, without changing the method's answer.
plain_comparison <- function(value, expected, label) {
  if (length(value) != length(expected) || any(!is.finite(value)))
    stop("invalid output for ", label, ": length=", length(value), ", expected=", length(expected))
  error <- max(abs(value - expected))
  if (error > 1e-9) stop("numerical check failed for ", label, ": maximum absolute error=", error)
  list(max_abs_error = error, bitwise_equal = identical(writeBin(as.double(value), raw()),
    writeBin(as.double(expected), raw())), comparisons = length(value))
}

# Time the complete teaching-method call, leaving input loading, gc and comparison outside.
plain_call <- function(method, input) {
  spec <- input$spec
  gc()
  start <- proc.time()
  value <- method(input$x, input$queries, spec$span, spec$degree, spec$cell)
  clock <- proc.time() - start
  list(value = value, elapsed_seconds = unname(clock[["elapsed"]]),
       user_seconds = unname(clock[["user.self"]]), system_seconds = unname(clock[["sys.self"]]))
}

# Audit named array payloads, not total allocation, native workspace, or peak resident memory.
plain_array_row <- function(method, input) {
  spec <- input$spec
  neighbours <- min(spec$n, floor(spec$n * spec$span + 1e-5))
  columns <- if (spec$degree == 1L) spec$d + 1L else (spec$d + 1L) * (spec$d + 2L) / 2L
  data.frame(build = method, case = spec$id, N = spec$n, predictors = spec$d,
    neighbourhood_rows = neighbours, design_columns = columns,
    local_matrix_bytes = 8 * neighbours * columns, input_matrix_bytes = 8 * spec$n * spec$d,
    operator_bytes = 8 * spec$n,
    blend_matrix_bytes = if (method == "full") 8 * (spec$d + 1L) * spec$vertices else 32,
    memory_method = "named_array_payload_formula")
}

# Save source counts with and without comments; no harness or package adapter is counted as method code.
plain_source_rows <- function(owner) {
  files <- c(full = "method.R", one_predictor = "one-predictor.R")
  do.call(rbind, lapply(names(files), function(name) {
    text <- readLines(file.path(owner, "src", files[[name]]), warn = FALSE)
    code <- text[nzchar(trimws(text)) & !grepl("^[[:space:]]*#", text)]
    data.frame(build = name, path = file.path("src", files[[name]]),
      physical_lines = length(text), code_lines = length(code), widest_code_line = max(nchar(code)))
  }))
}

# Run every applicable fixture and retain the checked values as well as per-case summaries.
plain_checks <- function(methods, artifact, tables, values) {
  rows <- arrays <- list()
  cases <- list.dirs(file.path(artifact, "checks"), recursive = FALSE, full.names = TRUE)
  for (i in seq_along(cases)) {
    input <- plain_read_input(cases[[i]])
    message(sprintf("[%d/%d] checking %s", i, length(cases), input$spec$id))
    for (name in names(methods)) {
      if (name == "one_predictor" && input$spec$d != 1L) next
      observed <- plain_call(methods[[name]], input)
      comparison <- plain_comparison(observed$value, input$expected, paste(name, input$spec$id))
      rows[[length(rows) + 1L]] <- data.frame(build = name, case = input$spec$id,
        predictors = input$spec$d, comparisons = comparison$comparisons,
        max_abs_error = comparison$max_abs_error, bitwise_equal = comparison$bitwise_equal,
        elapsed_seconds = observed$elapsed_seconds, user_seconds = observed$user_seconds)
      arrays[[length(arrays) + 1L]] <- plain_array_row(name, input)
      saveRDS(list(actual = observed$value, expected = input$expected),
        file.path(values, paste0(name, "-", input$spec$id, ".rds")))
    }
  }
  utils::write.csv(do.call(rbind, rows), file.path(tables, "checks.csv"), row.names = FALSE)
  utils::write.csv(do.call(rbind, arrays), file.path(tables, "case-arrays.csv"), row.names = FALSE)
}

# Alternate method order between repetitions, and keep each raw CPU and elapsed reading.
plain_growth <- function(methods, artifact, tables, sizes, rounds) {
  raw <- summary <- list()
  for (i in seq_along(sizes)) {
    n <- sizes[[i]]
    input <- plain_read_input(file.path(artifact, "growth", paste0("n", n)))
    message(sprintf("[%d/%d] measuring N=%d, %d calls per method", i, length(sizes), n, rounds))
    collected <- stats::setNames(lapply(methods, function(x) list()), names(methods))
    for (r in seq_len(rounds)) for (name in if (r %% 2L) names(methods) else rev(names(methods))) {
      observed <- plain_call(methods[[name]], input)
      comparison <- plain_comparison(observed$value, input$expected, paste(name, "N=", n, "round=", r))
      row <- data.frame(build = name, N = n, repetition = r,
        elapsed_seconds = observed$elapsed_seconds, user_seconds = observed$user_seconds,
        system_seconds = observed$system_seconds, max_abs_error = comparison$max_abs_error,
        bitwise_equal = comparison$bitwise_equal)
      raw[[length(raw) + 1L]] <- row
      collected[[name]][[r]] <- row
    }
    for (name in names(methods)) {
      data <- do.call(rbind, collected[[name]])
      arrays <- plain_array_row(name, input)
      summary[[length(summary) + 1L]] <- data.frame(build = name, N = n, repetitions = rounds,
        median_seconds = median(data$elapsed_seconds), min_seconds = min(data$elapsed_seconds),
        max_seconds = max(data$elapsed_seconds), sd_seconds = sd(data$elapsed_seconds),
        median_user_seconds = median(data$user_seconds), max_abs_error = max(data$max_abs_error),
        bitwise_equal = all(data$bitwise_equal), local_matrix_bytes = arrays$local_matrix_bytes,
        blend_matrix_bytes = arrays$blend_matrix_bytes, memory_method = arrays$memory_method)
    }
    utils::write.csv(do.call(rbind, raw), file.path(tables, "growth-rounds.csv"), row.names = FALSE)
    utils::write.csv(do.call(rbind, summary), file.path(tables, "growth.csv"), row.names = FALSE)
  }
}

# Trace only the complete method call, not input setup, garbage collection or verification.
plain_trace_call <- function(method, x, queries, span, degree, cell, trace) {
  force(x); force(queries); force(span); force(degree); force(cell)
  Rprofmem(trace, threshold = 0)
  on.exit(Rprofmem(NULL))
  method(x, queries, span, degree, cell)
}

# Sum byte-bearing R heap allocation records; page events have no per-event byte count.
plain_memory_call <- function(method, input, label, trace_dir) {
  spec <- input$spec
  trace <- tempfile("allocations-", tmpdir = trace_dir)
  on.exit(unlink(trace))
  gc()
  value <- plain_trace_call(method, input$x, input$queries, spec$span, spec$degree, spec$cell, trace)
  records <- readLines(trace, warn = FALSE)
  events <- grepl("^[0-9]+ ", records)
  bytes <- as.double(sub(" .*", "", records[events]))
  if (!length(bytes) || anyNA(bytes) || any(!events & !startsWith(records, "new page:")))
    stop("unreadable Rprofmem allocation records for ", label)
  c(list(total_allocated_bytes = sum(bytes), allocation_events = length(bytes),
         unpriced_page_events = sum(!events), memory_method = "rprofmem_total"),
    plain_comparison(value, input$expected, label))
}

# Record one separate allocation trace per size and method without overwriting the elapsed measurements.
plain_memory <- function(methods, artifact, owner, sizes, runtime) {
  if (!capabilities("profmem")) stop("this R build cannot trace allocations with Rprofmem()")
  trace_dir <- file.path(owner, ".intermediates/memory")
  dir.create(trace_dir, recursive = TRUE, showWarnings = FALSE)
  warm <- plain_read_input(file.path(artifact, "growth/n100"))
  rows <- list()
  for (method in methods) invisible(method(warm$x, warm$queries, 0.5, 2L, 0.2))
  for (i in seq_along(sizes)) {
    n <- sizes[[i]]
    input <- plain_read_input(file.path(artifact, "growth", paste0("n", n)))
    message(sprintf("[%d/%d] tracing R allocations at N=%d", i, length(sizes), n))
    for (name in names(methods)) {
      traced <- plain_memory_call(methods[[name]], input, paste(name, "N=", n), trace_dir)
      rows[[length(rows) + 1L]] <- data.frame(build = name, N = n, traced)
    }
  }
  results <- file.path(owner, ".results")
  utils::write.csv(do.call(rbind, rows), file.path(results, "tables/memory.csv"), row.names = FALSE)
  write_json(list(runtime = runtime, sizes = sizes, repetitions = 1L, trace_threshold_bytes = 0,
    method = "rprofmem_total", input = "plain-inputs-v1", r = R.version.string,
    scope = "total bytes in priced R heap events during one method call; includes freed allocations and the returned factor vector",
    exclusions = "unpriced heap-page events and untracked native workspaces; not live memory or peak RSS",
    baseline = "r-growth/growth.csv: native workspace request, not total allocations"),
    file.path(results, "json/memory-run.json"))
}

# Use the project's existing BLAS probe and frozen R baseline rather than a second timing harness.
plain_run <- function(root, owner, options) {
  for (name in c("common.R", "variant.R", "memory.R", "growth-builds.R", "growth.R"))
    source(file.path(root, "shared/harness", name))
  source(file.path(root, "shared/plain/inputs.R"))
  runtime <- growth_blas_runtime(root, owner)
  if (runtime$threads != 1L) stop("BLAS threads=", runtime$threads, "; expected 1")
  artifact <- plain_inputs(root)
  results <- file.path(owner, ".results")
  tables <- file.path(results, "tables")
  values <- file.path(results, "values")
  dir.create(tables, recursive = TRUE, showWarnings = FALSE)
  dir.create(values, recursive = TRUE, showWarnings = FALSE)
  methods <- plain_methods(owner)
  if (!options$memory_only) {
    plain_checks(methods, artifact, tables, values)
    utils::write.csv(plain_source_rows(owner), file.path(tables, "source-lines.csv"), row.names = FALSE)
    if (!options$checks_only) plain_growth(methods, artifact, tables, options$sizes, options$rounds)
  }
  if (!options$checks_only) plain_memory(methods, artifact, owner, options$sizes, runtime)
  if (options$memory_only) return(invisible(NULL))
  write_json(list(runtime = runtime, reference_artifact = "r-growth", inputs_artifact = "plain-inputs-v1",
    interpretation = "readable teaching methods; numerical agreement is not bit identity or native API equivalence",
    numerical_check_threshold = 1e-9, sizes = options$sizes, repetitions = options$rounds, checks_only = options$checks_only,
    timed_scope = "complete loess_se_norm call; includes tree construction and all queries; input loading, gc and checking excluded",
    baseline_scope = "saved five elapsed predict(se=TRUE) calls; fit construction excluded; different run and BLAS backend",
    memory_scope = "separate Rprofmem trace in tables/memory.csv; named matrix payloads in timing table are an audit only",
    r = R.version.string, platform = R.version$platform), file.path(results, "json", "run.json"))
}
