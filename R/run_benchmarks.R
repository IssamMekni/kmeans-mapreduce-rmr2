source("R/common.R")
args <- commandArgs(trailingOnly = TRUE)
input_path <- if (length(args) >= 1L) args[[1L]] else "data/processed/standardized.csv"
output_dir <- if (length(args) >= 2L) args[[2L]] else "results/household_power"
k <- if (length(args) >= 3L) as.integer(args[[3L]]) else 5L
seed <- if (length(args) >= 4L) as.integer(args[[4L]]) else default_seed
sizes_arg <- if (length(args) >= 5L) args[[5L]] else "1000,10000,100000,500000,1000000,full"
repetitions <- if (length(args) >= 6L) as.integer(args[[6L]]) else 3L

source("R/kmeans_classic.R")
source("R/kmeans_mapreduce.R")
if (!file.exists(input_path)) {
  stop("Standardized data not found: ", input_path, ". Run Rscript R/prepare_data.R first.")
}
if (is.na(k) || is.na(seed) || is.na(repetitions) || k < 1L || repetitions < 1L) {
  stop("K, seed, and repetition count must be valid; K and repetitions must be positive.")
}
sizes_text <- trimws(strsplit(sizes_arg, ",", fixed = TRUE)[[1L]])
if (any(!grepl("^(full|[1-9][0-9]*)$", sizes_text))) {
  stop("Sizes must be positive integers or 'full', separated by commas.")
}
full <- read_feature_data(input_path)
requested_sizes <- vapply(sizes_text, function(size) {
  if (size == "full") nrow(full$x) else as.numeric(size)
}, numeric(1L))
if (any(requested_sizes < k)) {
  stop("Every requested dataset size must contain at least K observations.")
}

dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
results <- list()
temporary_root <- tempfile("household-power-benchmarks-")
dir.create(temporary_root)

for (i in seq_along(requested_sizes)) {
  size <- as.integer(requested_sizes[[i]])
  if (size > nrow(full$x)) {
    error <- paste("Requested", size, "rows but only", nrow(full$x), "clean rows are available.")
    warning(error)
    results[[length(results) + 1L]] <- data.frame(
      dataset = size, method = c("classical", "mapreduce"), rows = size, clusters = k,
      iterations = NA_integer_, elapsed_seconds = NA_real_, elapsed_sd_seconds = NA_real_,
      wcss = NA_real_, centroid_rmse = NA_real_, wcss_difference = NA_real_,
      backend = c("in-memory R", paste0("rmr2/", Sys.getenv("RMR2_BACKEND", "hadoop"))),
      status = "unavailable", converged = FALSE, error = error, seed = seed,
      tolerance = default_tolerance, max_iterations = default_max_iterations,
      stringsAsFactors = FALSE
    )
    next
  }

  if (size == nrow(full$x)) {
    selected <- full$data
    benchmark_path <- input_path
  } else {
    set.seed(seed + size)
    row_ids <- sort(sample.int(nrow(full$x), size, replace = FALSE))
    selected <- full$data[row_ids, , drop = FALSE]
    benchmark_path <- file.path(temporary_root, paste0("standardized_", size, ".csv"))
    write.csv(selected, benchmark_path, row.names = FALSE)
  }
  dataset_output <- file.path(output_dir, paste0("rows_", size))
  centers <- initial_centers(
    as.matrix(selected[, feature_columns, drop = FALSE]),
    k,
    seed
  )

  methods <- list(
    classical = function() run_classic_kmeans(
      benchmark_path, dataset_output, k, seed, initial = centers, repetitions = repetitions
    ),
    mapreduce = function() run_mapreduce_kmeans(
      benchmark_path, dataset_output, k, seed, initial = centers
    )
  )
  size_results <- list()
  for (method in names(methods)) {
    result <- tryCatch(
      methods[[method]](),
      error = function(error) {
        message("ERROR: ", method, " failed for ", size, " rows: ", conditionMessage(error))
        data.frame(
          method = method, rows = size, clusters = k, iterations = NA_integer_,
          elapsed_seconds = NA_real_, elapsed_sd_seconds = NA_real_, wcss = NA_real_,
          centroid_rmse = NA_real_, wcss_difference = NA_real_,
          backend = if (method == "classical") "in-memory R" else
            paste0("rmr2/", Sys.getenv("RMR2_BACKEND", "hadoop")),
          status = "failure", converged = FALSE, error = conditionMessage(error),
          stringsAsFactors = FALSE
        )
      }
    )
    result$dataset <- size
    result$seed <- seed
    result$tolerance <- default_tolerance
    result$max_iterations <- default_max_iterations
    if (!"elapsed_sd_seconds" %in% names(result)) result$elapsed_sd_seconds <- 0
    if (!"error" %in% names(result)) result$error <- NA_character_
    size_results[[method]] <- result
  }
  centroid_rmse <- NA_real_
  wcss_difference <- NA_real_
  if (all(vapply(size_results, function(result) result$status[[1L]] == "success", logical(1L)))) {
    classical_centers <- as.matrix(read.csv(
      file.path(dataset_output, "classical_centroids.csv"),
      check.names = FALSE
    )[, feature_columns, drop = FALSE])
    mapreduce_centers <- as.matrix(read.csv(
      file.path(dataset_output, "mapreduce_centroids.csv"),
      check.names = FALSE
    )[, feature_columns, drop = FALSE])
    if (!identical(dim(classical_centers), dim(mapreduce_centers))) {
      stop("Classical and MapReduce centroid matrices have different dimensions for ", size, " rows.")
    }
    centroid_rmse <- sqrt(mean((classical_centers - mapreduce_centers) ^ 2))
    wcss_difference <- abs(size_results$classical$wcss - size_results$mapreduce$wcss)
  }
  for (method in names(size_results)) {
    size_results[[method]]$centroid_rmse <- centroid_rmse
    size_results[[method]]$wcss_difference <- wcss_difference
    results[[length(results) + 1L]] <- size_results[[method]]
  }
}

columns <- c(
  "dataset", "method", "rows", "clusters", "iterations", "elapsed_seconds",
  "elapsed_sd_seconds", "wcss", "centroid_rmse", "wcss_difference",
  "backend", "status", "converged", "error",
  "seed", "tolerance", "max_iterations"
)
results <- lapply(results, function(result) {
  for (column in setdiff(columns, names(result))) result[[column]] <- NA
  result[, columns, drop = FALSE]
})
comparison <- do.call(rbind, results)
write.csv(comparison, file.path(output_dir, "comparison.csv"), row.names = FALSE)
write.csv(
  comparison[comparison$status != "success", , drop = FALSE],
  file.path(output_dir, "failed_runs.csv"),
  row.names = FALSE
)
dataset_metadata_path <- "data/raw/source_metadata.csv"
dataset_version <- if (file.exists(dataset_metadata_path)) {
  read.csv(dataset_metadata_path, stringsAsFactors = FALSE)$archive_md5[[1L]]
} else {
  "source metadata unavailable"
}
elbow_results_path <- file.path(output_dir, "elbow", "elbow_results.csv")
elbow_metadata <- if (file.exists(elbow_results_path)) {
  elbow_results <- read.csv(elbow_results_path)
  list(
    rows = max(elbow_results$dataset_rows, na.rm = TRUE),
    max_k = max(elbow_results$k, na.rm = TRUE)
  )
} else {
  list(rows = NA_integer_, max_k = NA_integer_)
}
write.csv(
  data.frame(
    seed = seed,
    selected_k = k,
    tolerance = default_tolerance,
    max_iterations = default_max_iterations,
    dataset_rows = nrow(full$x),
    elbow_dataset_rows = elbow_metadata$rows,
    elbow_max_k = elbow_metadata$max_k,
    dataset_version_md5 = dataset_version,
    r_version = as.character(getRversion()),
    rmr2_version = if (requireNamespace("rmr2", quietly = TRUE)) as.character(utils::packageVersion("rmr2")) else "not installed",
    ggplot2_version = if (requireNamespace("ggplot2", quietly = TRUE)) as.character(utils::packageVersion("ggplot2")) else "not installed",
    backend = Sys.getenv("RMR2_BACKEND", "hadoop"),
    requested_sizes = paste(sizes_text, collapse = ","),
    repetitions = repetitions,
    generated_utc = format(Sys.time(), tz = "UTC", usetz = TRUE),
    stringsAsFactors = FALSE
  ),
  file.path(output_dir, "run_configuration.csv"),
  row.names = FALSE
)
print(comparison)
unlink(temporary_root, recursive = TRUE)

