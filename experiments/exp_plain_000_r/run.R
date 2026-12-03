# Check and measure the readable R teaching methods, without altering their source.
main <- function(owner, args = character()) {
  source(file.path(owner, "src/utils/args.R"))
  source(file.path(owner, "src/modules/measure.R"))
  options <- plain_args(args)
  options$profile <- !"--no-profile" %in% args
  root <- dirname(dirname(owner))
  profile <- file.path(owner, ".results/profile/run.Rprof")
  if (options$profile) {
    dir.create(dirname(profile), recursive = TRUE, showWarnings = FALSE)
    Rprof(profile)
  }
  tryCatch(plain_run(root, owner, options),
    finally = if (options$profile) Rprof(NULL))
}

# A fresh worker receives thread limits before its arithmetic library loads.
# source() defines the entry but starts no worker, output or profiler.
if (sys.nframe() == 0L) {
  file <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1L])
  owner <- dirname(normalizePath(gsub("~+~", " ", file, fixed = TRUE)))
  code <- paste0("source(", deparse(file.path(owner, "run.R")), "); main(", deparse(owner), ", ",
    paste(deparse(commandArgs(TRUE)), collapse = ""), ")")
  status <- system2(file.path(R.home("bin"), "Rscript"), c("-e", shQuote(code)),
    env = c("OMP_NUM_THREADS=1", "OPENBLAS_NUM_THREADS=1", "VECLIB_MAXIMUM_THREADS=1"))
  quit(status = status)
}
