fit_classic_kmeans <- function(x, initial, tolerance = default_tolerance, max_iterations = default_max_iterations) {
  if (!is.matrix(x) || !is.matrix(initial) || ncol(x) != ncol(initial) ||
      nrow(initial) < 1L || length(max_iterations) != 1L || !is.finite(max_iterations) ||
      max_iterations != as.integer(max_iterations) || max_iterations < 1L ||
      length(tolerance) != 1L || !is.finite(tolerance) ||
      tolerance < 0 || any(!is.finite(initial))) {
    stop("Invalid K-means inputs or convergence settings.")
  }
  centers <- initial
  history <- list(centers)
  converged <- FALSE

  for (iteration in seq_len(max_iterations)) {
    assignments <- nearest_clusters(x, centers)
    updated <- update_centers(x, assignments, centers)
    movement <- max(sqrt(rowSums((updated - centers) ^ 2)))
    centers <- updated
    history[[length(history) + 1L]] <- centers
    if (movement <= tolerance) {
      converged <- TRUE
      break
    }
  }
  assignments <- nearest_clusters(x, centers)
  if (any(!is.finite(centers))) {
    stop("Classical K-means produced non-finite centroids.")
  }
  list(
    centers = centers,
    assignments = assignments,
    iterations = length(history) - 1L,
    history = history,
    converged = converged
  )
}

run_classic_kmeans <- function(
    data_path, output_dir, k, seed = default_seed, max_iterations = default_max_iterations,
    tolerance = default_tolerance, repetitions = 1L, initial = NULL) {
  if (length(repetitions) != 1L || !is.finite(repetitions) ||
      repetitions != as.integer(repetitions) || repetitions < 1L) {
    stop("Repetition count must be a positive integer.")
  }
  input <- read_feature_data(data_path)
  x <- input$x
  if (is.null(initial)) {
    initial <- initial_centers(x, k, seed)
  }
  if (nrow(initial) != k || ncol(initial) != ncol(x)) {
    stop("Initial centroid dimensions do not match K and the feature matrix.")
  }

  times <- numeric(repetitions)
  fit <- NULL
  for (repetition in seq_len(repetitions)) {
    started <- proc.time()[["elapsed"]]
    fit <- fit_classic_kmeans(x, initial, tolerance, max_iterations)
    times[[repetition]] <- proc.time()[["elapsed"]] - started
  }
  metrics <- write_method_result(
    output_dir, "classical", input$data, x, fit$assignments, fit$centers,
    initial, mean(times), fit$iterations, "in-memory R"
  )
  metrics$elapsed_sd_seconds <- if (length(times) > 1L) stats::sd(times) else 0
  metrics$converged <- fit$converged
  write.csv(metrics, file.path(output_dir, "classical_metrics.csv"), row.names = FALSE)
  write_centroid_history(file.path(output_dir, "classical_centroid_history.csv"), fit$history)
  if (!fit$converged) {
    warning("Classical K-means reached the iteration limit before convergence.")
  }
  metrics
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  data_path <- if (length(args) >= 1L) args[[1L]] else "data/processed/standardized.csv"
  output_dir <- if (length(args) >= 2L) args[[2L]] else "results/household_power/classical"
  k <- if (length(args) >= 3L) as.integer(args[[3L]]) else 5L
  seed <- if (length(args) >= 4L) as.integer(args[[4L]]) else default_seed
  source("R/common.R")
  print(run_classic_kmeans(data_path, output_dir, k, seed))
}
