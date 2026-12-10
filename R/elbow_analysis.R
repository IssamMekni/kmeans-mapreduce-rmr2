source("R/common.R")
args <- commandArgs(trailingOnly = TRUE)
data_path <- if (length(args) >= 1L) args[[1L]] else "data/processed/standardized.csv"
output_dir <- if (length(args) >= 2L) args[[2L]] else "results/household_power/elbow"
max_rows <- if (length(args) >= 3L) as.integer(args[[3L]]) else 10000L
max_k <- if (length(args) >= 4L) as.integer(args[[4L]]) else 10L
seed <- if (length(args) >= 5L) as.integer(args[[5L]]) else default_seed

source("R/kmeans_classic.R")
source("R/kmeans_mapreduce.R")
full <- read_feature_data(data_path)
if (is.na(max_rows) || max_rows < 2L || is.na(max_k) || max_k < 1L) {
  stop("Elbow row count and maximum K must be positive valid integers.")
}
data <- full$data
if (max_rows < nrow(full$x)) {
  set.seed(seed)
  selected_rows <- sort(sample.int(nrow(full$x), max_rows, replace = FALSE))
  data <- full$data[selected_rows, , drop = FALSE]
  temporary_data <- tempfile(fileext = ".csv", tmpdir = tempdir())
  write.csv(data, temporary_data, row.names = FALSE)
  benchmark_path <- temporary_data
} else {
  benchmark_path <- data_path
}
x <- as.matrix(data[, feature_columns, drop = FALSE])
max_k <- min(max_k, nrow(x))
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
results <- list()

for (k in seq_len(max_k)) {
  centers <- initial_centers(x, k, seed)
  run_dir <- file.path(output_dir, paste0("k_", k))
  for (method in c("classical", "mapreduce")) {
    result <- tryCatch(
      if (method == "classical") {
        run_classic_kmeans(benchmark_path, run_dir, k, seed, initial = centers)
      } else {
        run_mapreduce_kmeans(benchmark_path, run_dir, k, seed, initial = centers)
      },
      error = function(error) {
        message("ERROR: ", method, " elbow run failed for K=", k, ": ", conditionMessage(error))
        data.frame(
          method = method, rows = nrow(x), clusters = k, iterations = NA_integer_,
          elapsed_seconds = NA_real_, elapsed_sd_seconds = NA_real_, wcss = NA_real_,
          backend = if (method == "classical") "in-memory R" else
            paste0("rmr2/", Sys.getenv("RMR2_BACKEND", "hadoop")),
          status = "failure", converged = FALSE, error = conditionMessage(error),
          stringsAsFactors = FALSE
        )
      }
    )
    if (!"elapsed_sd_seconds" %in% names(result)) result$elapsed_sd_seconds <- 0
    if (!"converged" %in% names(result)) result$converged <- NA
    result$k <- k
    result$method <- method
    result$seed <- seed
    result$dataset_rows <- nrow(x)
    if (!"error" %in% names(result)) result$error <- NA_character_
    results[[length(results) + 1L]] <- result
  }
}

elbow_columns <- c(
  "k", "method", "dataset_rows", "rows", "clusters", "iterations",
  "elapsed_seconds", "elapsed_sd_seconds", "wcss", "backend", "status",
  "converged", "error", "seed"
)
results <- lapply(results, function(result) {
  for (column in setdiff(elbow_columns, names(result))) result[[column]] <- NA
  result[, elbow_columns, drop = FALSE]
})
elbow <- do.call(rbind, results)
write.csv(elbow, file.path(output_dir, "elbow_results.csv"), row.names = FALSE)
write.csv(
  elbow[elbow$status != "success", , drop = FALSE],
  file.path(output_dir, "elbow_failures.csv"),
  row.names = FALSE
)
classical <- elbow[elbow$method == "classical" & elbow$status == "success", ]
if (nrow(classical) >= 3L) {
  selection <- select_elbow_k(elbow, seed)
  write.csv(
    selection,
    file.path(output_dir, "selected_k.csv"),
    row.names = FALSE
  )
  message("Elbow heuristic selects K = ", selection$selected_k, "; inspect the plot and justify the choice.")
} else {
  warning("At least three successful classical K values are needed to estimate an elbow.")
}
if (exists("temporary_data")) unlink(temporary_data)
