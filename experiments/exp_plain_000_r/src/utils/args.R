# Parse only declared measurement options, naming the offending argument on failure.
plain_args <- function(args) {
  modes <- c("--checks-only", "--memory-only")
  unknown <- args[!args %in% c("--no-profile", modes) & !grepl("^--(sizes|rounds)=", args)]
  if (length(unknown)) stop("unknown argument: ", paste(unknown, collapse = " "))
  if (all(modes %in% args)) stop("choose only one of ", paste(modes, collapse = ", "))
  option <- function(name, default) {
    found <- grep(paste0("^--", name, "="), args, value = TRUE)
    if (length(found) > 1L) stop("repeated --", name, ": ", paste(found, collapse = " "))
    if (length(found)) sub(paste0("^--", name, "="), "", found) else default
  }
  grid <- as.integer(10^seq(2, log10(45000), length.out = 12))
  sizes_text <- strsplit(option("sizes", paste(grid, collapse = ",")), ",")[[1L]]
  rounds_text <- option("rounds", "9")
  sizes <- suppressWarnings(as.integer(sizes_text))
  rounds <- suppressWarnings(as.integer(rounds_text))
  if (!length(sizes) || any(!grepl("^[0-9]+$", sizes_text)) || anyNA(sizes) ||
      any(!sizes %in% grid) || anyDuplicated(sizes))
    stop("--sizes must select unique standard-grid values: ", paste(sizes_text, collapse = ","))
  if (!grepl("^[0-9]+$", rounds_text) || is.na(rounds) || rounds < 1L)
    stop("invalid --rounds: ", rounds_text)
  list(sizes = sizes, rounds = rounds, checks_only = "--checks-only" %in% args,
       memory_only = "--memory-only" %in% args)
}
