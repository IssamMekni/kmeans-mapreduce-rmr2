run_mapreduce_kmeans <- function(
    data_path,
    output_dir,
    k,
    seed,
    max_iterations = 100L,
    tolerance = 1e-6) {
  if (!requireNamespace("rmr2", quietly = TRUE)) {
    stop("Package 'rmr2' is required. Run Rscript R/verify_environment.R.")
  }
  source("R/common.R")
  rmr2::rmr.options(backend = "hadoop")

  input <- read_benchmark_data(data_path)
  x <- input$x
  data_frame <- data.frame(record_id = as.numeric(input$data$record_id), x, check.names = FALSE)
  centers <- initial_centers(x, k, seed)
  started <- proc.time()[["elapsed"]]
  hdfs_input <- rmr2::to.dfs(data_frame)
  on.exit(rmr2::dfs.rmr(hdfs_input), add = TRUE)

  converged <- FALSE
  iterations <- 0L

  for (iteration in seq_len(max_iterations)) {
    old_centers <- centers
    reduced <- rmr2::mapreduce(
      input = hdfs_input,
      map = function(key, values) {
        points <- as.matrix(values)
        features <- points[, -1L, drop = FALSE]
        distance_matrix <- outer(rowSums(features * features), rowSums(centers * centers), "+") -
          2 * tcrossprod(features, centers)
        cluster <- max.col(-pmax(distance_matrix, 0), ties.method = "first")
        rmr2::keyval(cluster, values)
      },
      reduce = function(clusters, points) {
        points <- as.matrix(points)
        unique_clusters <- unique(clusters)
        centroids <- t(vapply(
          unique_clusters,
          function(cluster) colMeans(points[clusters == cluster, -1L, drop = FALSE]),
          numeric(ncol(points) - 1L)
        ))
        rmr2::keyval(unique_clusters, as.data.frame(centroids))
      },
      vectorized.reduce = TRUE,
      input.format = "native",
      output.format = "native",
      verbose = FALSE
    )
    reduced_data <- rmr2::from.dfs(reduced)
    if (length(reduced_data) == 0L) {
      stop("Hadoop returned no centroids during iteration ", iteration, ".")
    }

    present <- as.integer(rmr2::keys(reduced_data))
    centers[present, ] <- as.matrix(rmr2::values(reduced_data))

    empty <- setdiff(seq_len(k), present)
    if (length(empty) > 0L) {
      nearest_distance <- apply(squared_distances(x, centers), 1L, min)
      candidates <- order(nearest_distance, decreasing = TRUE)
      used <- integer()
      for (cluster in empty) {
        candidate <- candidates[!candidates %in% used][[1L]]
        centers[cluster, ] <- x[candidate, ]
        used <- c(used, candidate)
      }
    }

    iterations <- iteration
    if (max(abs(centers - old_centers)) <= tolerance) {
      converged <- TRUE
      break
    }
  }

  assigned <- rmr2::mapreduce(
    input = hdfs_input,
    map = function(key, values) {
      points <- as.matrix(values)
      features <- points[, -1L, drop = FALSE]
      distance_matrix <- outer(rowSums(features * features), rowSums(centers * centers), "+") -
        2 * tcrossprod(features, centers)
      cluster <- max.col(-pmax(distance_matrix, 0), ties.method = "first")
      rmr2::keyval(as.integer(points[, 1L]), as.integer(cluster))
    },
    input.format = "native",
    output.format = "native",
    verbose = FALSE
  )
  assignment_data <- rmr2::from.dfs(assigned)
  assignment_order <- order(as.integer(rmr2::keys(assignment_data)))
  assignments <- as.integer(unlist(rmr2::values(assignment_data)))[assignment_order]
  if (length(assignments) != nrow(x) || anyNA(assignments)) {
    stop("Final Hadoop assignment output did not contain exactly one cluster per row.")
  }

  elapsed <- proc.time()[["elapsed"]] - started
  metrics <- write_method_result(
    output_dir, "mapreduce", input$data, x, assignments, centers,
    elapsed, iterations
  )
  if (!converged) {
    warning("MapReduce K-means reached the iteration limit before convergence.")
  }
  metrics
}

