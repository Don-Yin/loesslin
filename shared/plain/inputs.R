# Shared frozen inputs for the readable R and NumPy teaching methods; source() defines only.
plain_case_specs <- function() {
  data.frame(
    id = c("d1-n100-deg2", "d1-n1000-deg2", "d1-n20000-deg2", "d1-n3000-deg1",
           "d1-n3000-span75", "d1-n3000-cell05", "d2-n2000-deg2", "d2-n2000-deg1", "d2-n4000-cell05"),
    d = c(1L, 1L, 1L, 1L, 1L, 1L, 2L, 2L, 2L),
    n = c(100L, 1000L, 20000L, 3000L, 3000L, 3000L, 2000L, 2000L, 4000L),
    m = c(80L, 80L, 80L, 200L, 200L, 200L, 80L, 80L, 120L),
    span = c(0.5, 0.5, 0.5, 0.2, 0.75, 0.3, 0.5, 0.3, 0.3),
    degree = c(2L, 2L, 2L, 1L, 2L, 2L, 2L, 1L, 2L),
    cell = c(0.2, 0.2, 0.2, 0.2, 0.2, 0.05, 0.2, 0.2, 0.05))
}

# Recreate the nine 2026-11-18 cases using R's own normalized coordinates and se.fit / s.
plain_check_input <- function(spec) {
  set.seed(20261118 + spec$n + 10L * spec$d + spec$degree)
  x <- matrix(runif(spec$n * spec$d, -3, 3), spec$n, spec$d,
              dimnames = list(NULL, paste0("x", seq_len(spec$d))))
  y <- sin(x[, 1L]) + rnorm(spec$n, sd = 0.35)
  queries <- vapply(seq_len(spec$d), function(j)
    runif(spec$m, quantile(x[, j], 0.01), quantile(x[, j], 0.99)), numeric(spec$m))
  colnames(queries) <- colnames(x)
  fit <- stats::loess(reformulate(colnames(x), "y"), data.frame(y, x),
    span = spec$span, degree = spec$degree, control = loess.control(cell = spec$cell))
  prediction <- stats::predict(fit, data.frame(queries), se = TRUE)
  list(x = sweep(x, 2L, fit$divisor, "/"),
       queries = sweep(queries, 2L, fit$divisor, "/"),
       expected = prediction$se.fit / fit$s, vertices = unname(fit$kd$parameter["nv"]))
}

# Write one portable case as little-endian doubles, with column-major matrix layout.
plain_write_input <- function(dir, group, spec, input, upstream) {
  unit <- file.path(group, spec$id)
  target <- file.path(dir, unit)
  dir.create(target, recursive = TRUE, showWarnings = FALSE)
  for (name in c("x", "queries", "expected"))
    writeBin(as.double(input[[name]]), file.path(target, paste0(name, ".bin")),
             size = 8L, endian = "little")
  metadata <- c(spec, list(vertices = input$vertices, r = R.version.string,
    matrix_order = "column-major", endian = "little", expected = "predict(se=TRUE)$se.fit / fit$s"))
  jsonlite::write_json(metadata, file.path(target, "case.json"), auto_unbox = TRUE, pretty = TRUE, digits = NA)
  paths <- file.path(unit, c("case.json", "x.bin", "queries.bin", "expected.bin"))
  data.frame(path = paths, upstream_path = upstream,
    producer_job = "Rscript experiments/exp_plain_000_r/run.R", stringsAsFactors = FALSE)
}

# Refuse partial or differently declared artifacts, rather than silently rebuilding frozen data.
plain_validate_inputs <- function(root) {
  dir <- file.path(root, "experiments/shared/artifacts/plain-inputs-v1")
  path <- file.path(dir, "manifest.json")
  if (!file.exists(path)) stop("missing frozen inputs: ", path, "; run the plain R experiment first")
  manifest <- jsonlite::read_json(path, simplifyVector = TRUE)
  if (manifest$schema_version != 1L || manifest$artifact_id != "plain-inputs-v1" ||
      manifest$producer_experiment != "exp_plain_000_r" || manifest$case_count != 9L ||
      !identical(as.integer(manifest$growth_sizes), as.integer(10^seq(2, log10(45000), length.out = 12))))
    stop("invalid frozen input manifest: ", path)
  files <- manifest$files
  if (!nrow(files) || any(files$storage != "git") || anyDuplicated(files$path))
    stop("invalid frozen file inventory: ", path)
  missing <- files$path[!file.exists(file.path(dir, files$path))]
  if (length(missing)) stop("missing frozen payload in ", dir, ": ", paste(missing, collapse = ", "))
  for (group in c("checks", "growth")) {
    cases <- list.dirs(file.path(dir, group), recursive = FALSE, full.names = TRUE)
    if (length(cases) != if (group == "checks") 9L else 12L) stop("wrong ", group, " case count in ", dir)
    for (case in cases) {
      spec <- jsonlite::read_json(file.path(case, "case.json"), simplifyVector = TRUE)
      expected <- 8 * c(x.bin = spec$n * spec$d, queries.bin = spec$m * spec$d, expected.bin = spec$m)
      actual <- file.info(file.path(case, names(expected)))$size
      if (!identical(as.double(expected), as.double(actual))) stop("invalid binary lengths in ", case)
    }
  }
  dir
}

# Produce the shared artifact once; later runs verify it and never overwrite its payloads.
plain_inputs <- function(root) {
  dir <- file.path(root, "experiments/shared/artifacts/plain-inputs-v1")
  if (dir.exists(dir)) return(plain_validate_inputs(root))
  baseline <- growth_reference(root)
  if (is.null(baseline)) stop("missing shared R reference: experiments/shared/artifacts/r-growth")
  specs <- plain_case_specs()
  records <- list()
  for (i in seq_len(nrow(specs))) {
    spec <- as.list(specs[i, ])
    message(sprintf("[%d/21] freezing check %s", i, spec$id))
    records[[length(records) + 1L]] <- plain_write_input(dir, "checks", spec, plain_check_input(spec),
      "shared/plain/inputs.R:plain_check_input (original fixtures/make-cases.R, 2026-11-18)")
  }
  for (i in seq_along(growth_sizes())) {
    n <- growth_sizes()[i]
    message(sprintf("[%d/21] freezing growth N=%d", nrow(specs) + i, n))
    data <- toby_data(n)
    prediction <- baseline$predictions[[i]]$value
    spec <- list(id = paste0("n", n), d = 1L, n = n, m = 80L, span = 0.5, degree = 2L, cell = 0.2)
    input <- list(x = sweep(as.matrix(data$fit$x), 2L, data$fit$divisor, "/"),
      queries = sweep(as.matrix(data$nd), 2L, data$fit$divisor, "/"),
      expected = prediction$se.fit / prediction$residual.scale,
      vertices = unname(data$fit$kd$parameter["nv"]))
    records[[length(records) + 1L]] <- plain_write_input(dir, "growth", spec, input,
      "shared/harness/common.R:toby_data; experiments/shared/artifacts/r-growth/predictions.rds")
  }
  index <- do.call(rbind, records)
  utils::write.table(index, file.path(dir, "index.tsv"), sep = "\t", row.names = FALSE, quote = FALSE)
  paths <- c(index$path, "index.tsv")
  manifest <- list(schema_version = 1L, artifact_id = "plain-inputs-v1",
    producer_experiment = "exp_plain_000_r", case_count = 9L, growth_sizes = growth_sizes(),
    files = lapply(paths, function(path) list(path = path, storage = "git")),
    input = list(check_seed = "20261118 + n + 10*d + degree", growth_seed = 20261105L,
      case_generator = "shared/plain/inputs.R", reference = "R predict(se=TRUE)",
      normalization = "x and queries divided by fit$divisor; answer is se.fit / residual.scale"),
    runtime = list(r = R.version.string, OMP_NUM_THREADS = Sys.getenv("OMP_NUM_THREADS")))
  jsonlite::write_json(manifest, file.path(dir, "manifest.json"), auto_unbox = TRUE, pretty = TRUE, digits = NA)
  writeLines(c("# Plain-method inputs, version 1", "",
    "- Purpose: nine R reference checks and the standard twelve-size growth inputs.",
    "- Producer: `exp_plain_000_r`; `shared/plain/inputs.R`.",
    "- Upstream: the 2026-11-18 isolated case generator, promoted as `shared/plain/inputs.R`.",
    "- Growth inputs: `shared/harness/common.R:toby_data`.",
    "- Growth answers: frozen `r-growth/predictions.rds`; its timings stay in `r-growth/growth.csv`.",
    "- Consumers: `exp_plain_000_r` and `exp_plain_001_python`.",
    "- Files: `index.tsv` lists each payload, its upstream input and producer command.",
    "- Binary layout: little-endian doubles; matrices are column-major; answers are `se.fit / residual.scale`.",
    "- Regenerate only at a new artifact identity; the producer refuses to overwrite this frozen version.",
    "- Initial generation: `Rscript experiments/exp_plain_000_r/run.R`."), file.path(dir, "README.md"))
  plain_validate_inputs(root)
}

# Read the same binary payloads in R and NumPy without decimal round trips.
plain_read_input <- function(path) {
  spec <- jsonlite::read_json(file.path(path, "case.json"), simplifyVector = TRUE)
  read <- function(name, length) readBin(file.path(path, paste0(name, ".bin")),
    "double", n = length, size = 8L, endian = "little")
  list(spec = spec, x = matrix(read("x", spec$n * spec$d), spec$n, spec$d),
       queries = matrix(read("queries", spec$m * spec$d), spec$m, spec$d),
       expected = read("expected", spec$m))
}
