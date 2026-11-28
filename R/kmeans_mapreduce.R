run_mapreduce_kmeans <- function(
    data_path, output_dir, k, seed = default_seed, max_iterations = default_max_iterations,
    tolerance = default_tolerance, initial = NULL, backend = Sys.getenv("RMR2_BACKEND", "hadoop")) {
  if (!requireNamespace("rmr2", quietly = TRUE)) {
    stop("Package 'rmr2' is required. Build/use the provided Docker environment.")
  }
  if (length(backend) != 1L || !backend %in% c("hadoop", "local")) {
    stop("RMR2_BACKEND must be either 'hadoop' or 'local'.")
  }
  if (length(max_iterations) != 1L || !is.finite(max_iterations) ||
      max_iterations != as.integer(max_iterations) || max_iterations < 1L ||
      length(tolerance) != 1L || !is.finite(tolerance) || tolerance < 0) {
    stop("Maximum iterations must be positive and tolerance must be finite and non-negative.")
  }
  input <- read_feature_data(data_path)
  x <- input$x
  if (is.null(initial)) {
    initial <- initial_centers(x, k, seed)
  }
  if (nrow(initial) != k || ncol(initial) != ncol(x)) {
    stop("Initial centroid dimensions do not match K and the feature matrix.")
  }
  if (any(!is.finite(initial))) {
    stop("Initial centroids must contain only finite values.")
  }

  rmr2::rmr.options(backend = backend)
  started <- proc.time()[["elapsed"]]
  data_frame <- data.frame(record_id = as.numeric(input$data$record_id), x, check.names = FALSE)
  hdfs_input <- rmr2::to.dfs(data_frame)
  on.exit(rmr2::dfs.rmr(hdfs_input), add = TRUE)

  centers <- initial
  history <- list(centers)
  converged <- FALSE
  for (iteration in seq_len(max_iterations)) {
    current_centers <- centers
    reduced <- rmr2::mapreduce(
      input = hdfs_input,
      map = function(key, values) {
        points <- as.matrix(values)
        features <- points[, -1L, drop = FALSE]
        distances <- outer(rowSums(features * features), rowSums(current_centers * current_centers), "+") -
          2 * tcrossprod(features, current_centers)
        assignments <- max.col(-pmax(distances, 0), ties.method = "first")
        cluster_ids <- sort(unique(assignments))
        sufficient_statistics <- do.call(rbind, lapply(cluster_ids, function(cluster) {
          members <- features[assignments == cluster, , drop = FALSE]
          c(nrow(members), colSums(members))
        }))
        rmr2::keyval(as.integer(cluster_ids), as.data.frame(sufficient_statistics))
      },
      reduce = function(clusters, statistics) {
        cluster_ids <- unique(as.integer(clusters))
        values <- as.matrix(statistics)
        aggregated <- do.call(rbind, lapply(cluster_ids, function(cluster) {
          rows <- values[as.integer(clusters) == cluster, , drop = FALSE]
          c(sum(rows[, 1L]), colSums(rows[, -1L, drop = FALSE]))
        }))
        rmr2::keyval(cluster_ids, as.data.frame(aggregated))
      },
      vectorized.reduce = TRUE,
      input.format = "native",
      output.format = "native",
      verbose = FALSE
    )
    reduced_data <- rmr2::from.dfs(reduced)
    rmr2::dfs.rmr(reduced)
    if (length(reduced_data) == 0L) {
      stop("Hadoop returned no cluster sufficient statistics during iteration ", iteration, ".")
    }

    present <- as.integer(rmr2::keys(reduced_data))
    aggregate <- as.matrix(rmr2::values(reduced_data))
    if (nrow(aggregate) != length(present) || ncol(aggregate) != ncol(x) + 1L) {
      stop("Hadoop returned malformed cluster sufficient statistics.")
    }
    updated <- centers
    for (row in seq_along(present)) {
      cluster <- present[[row]]
      count <- aggregate[row, 1L]
      if (cluster < 1L || cluster > k || !is.finite(count) || count <= 0) {
        stop("Hadoop returned an invalid cluster ID or observation count.")
      }
      updated[cluster, ] <- aggregate[row, -1L] / count
    }
    empty <- setdiff(seq_len(k), present)
    if (length(empty) > 0L) {
      nearest_distance <- apply(squared_distances(x, centers), 1L, min)
      candidates <- order(nearest_distance, decreasing = TRUE)
      used <- integer()
      for (cluster in empty) {
        available <- candidates[!candidates %in% used]
        if (length(available) == 0L) {
          stop("Unable to reseed an empty MapReduce cluster.")
        }
        selected <- available[[1L]]
        updated[cluster, ] <- x[selected, ]
        used <- c(used, selected)
      }
    }

    movement <- max(sqrt(rowSums((updated - centers) ^ 2)))
    centers <- updated
    history[[length(history) + 1L]] <- centers
    if (movement <= tolerance) {
      converged <- TRUE
      break
    }
  }

  final_centers <- centers
  assigned <- rmr2::mapreduce(
    input = hdfs_input,
    map = function(key, values) {
      points <- as.matrix(values)
      features <- points[, -1L, drop = FALSE]
      distances <- outer(rowSums(features * features), rowSums(final_centers * final_centers), "+") -
        2 * tcrossprod(features, final_centers)
      assignments <- max.col(-pmax(distances, 0), ties.method = "first")
      rmr2::keyval(as.numeric(points[, 1L]), as.integer(assignments))
    },
    input.format = "native",
    output.format = "native",
    verbose = FALSE
  )
  on.exit(rmr2::dfs.rmr(assigned), add = TRUE)
  assignment_data <- rmr2::from.dfs(assigned)
  ids <- as.numeric(rmr2::keys(assignment_data))
  labels <- as.integer(unlist(rmr2::values(assignment_data), use.names = FALSE))
  assignment_order <- order(ids)
  ids <- ids[assignment_order]
  assignments <- labels[assignment_order]
  expected_ids <- as.numeric(input$data$record_id)
  if (length(assignments) != nrow(x) || anyNA(assignments) ||
      anyDuplicated(ids) || length(ids) != length(expected_ids) || any(ids != expected_ids)) {
    stop("Final Hadoop output must contain exactly one assignment for each input record.")
  }
  elapsed <- proc.time()[["elapsed"]] - started
  metrics <- write_method_result(
    output_dir, "mapreduce", input$data, x, assignments, centers, initial,
    elapsed, length(history) - 1L, paste0("rmr2/", backend)
  )
  metrics$converged <- converged
  write.csv(metrics, file.path(output_dir, "mapreduce_metrics.csv"), row.names = FALSE)
  write_centroid_history(file.path(output_dir, "mapreduce_centroid_history.csv"), history)
  write.csv(
    data.frame(
      backend = backend,
      hadoop_version = Sys.getenv("HADOOP_VERSION", unset = "not reported"),
      r_version = as.character(getRversion()),
      rmr2_version = as.character(utils::packageVersion("rmr2")),
      stringsAsFactors = FALSE
    ),
    file.path(output_dir, "mapreduce_configuration.csv"),
    row.names = FALSE
  )
  if (!converged) {
    warning("MapReduce K-means reached the iteration limit before convergence.")
  }
  metrics
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  data_path <- if (length(args) >= 1L) args[[1L]] else "data/processed/standardized.csv"
  output_dir <- if (length(args) >= 2L) args[[2L]] else "results/household_power/mapreduce"
  k <- if (length(args) >= 3L) as.integer(args[[3L]]) else 5L
  seed <- if (length(args) >= 4L) as.integer(args[[4L]]) else default_seed
  source("R/common.R")
  print(run_mapreduce_kmeans(data_path, output_dir, k, seed))
}
