feature_columns <- c(
  "Global_active_power",
  "Global_reactive_power",
  "Voltage",
  "Global_intensity",
  "Sub_metering_1",
  "Sub_metering_2",
  "Sub_metering_3"
)

default_seed <- 42L
default_tolerance <- 1e-6
default_max_iterations <- 100L

read_feature_data <- function(path) {
  if (!file.exists(path)) {
    stop("Standardized dataset not found: ", path)
  }
  data <- read.csv(path, check.names = FALSE)
  required <- c("record_id", feature_columns)
  if (!all(required %in% names(data)) || nrow(data) < 2L) {
    stop("Expected at least two rows and columns: ", paste(required, collapse = ", "))
  }
  x <- as.matrix(data[, feature_columns, drop = FALSE])
  storage.mode(x) <- "double"
  if (any(!is.finite(x))) {
    stop("Feature data contains missing or non-finite values: ", path)
  }
  record_ids <- suppressWarnings(as.numeric(data$record_id))
  if (anyNA(record_ids) || any(!is.finite(record_ids)) || anyDuplicated(record_ids)) {
    stop("record_id values must be non-missing and unique: ", path)
  }
  list(data = data, x = x)
}

initial_centers <- function(x, k, seed = default_seed) {
  if (length(k) != 1L || is.na(k) || k < 1L || k > nrow(x)) {
    stop("Cluster count must be between 1 and the number of input rows.")
  }
  set.seed(seed)
  x[sample.int(nrow(x), k), , drop = FALSE]
}

squared_distances <- function(x, centers) {
  distances <- outer(rowSums(x * x), rowSums(centers * centers), "+") -
    2 * tcrossprod(x, centers)
  pmax(distances, 0)
}

nearest_clusters <- function(x, centers) {
  max.col(-squared_distances(x, centers), ties.method = "first")
}

update_centers <- function(x, assignments, centers) {
  k <- nrow(centers)
  updated <- centers
  counts <- tabulate(assignments, nbins = k)
  for (cluster in seq_len(k)) {
    members <- which(assignments == cluster)
    if (length(members) > 0L) {
      updated[cluster, ] <- colMeans(x[members, , drop = FALSE])
    }
  }

  empty <- which(counts == 0L)
  if (length(empty) > 0L) {
    nearest_distance <- apply(squared_distances(x, centers), 1L, min)
    candidates <- order(nearest_distance, decreasing = TRUE)
    used <- integer()
    for (cluster in empty) {
      available <- candidates[!candidates %in% used]
      if (length(available) == 0L) {
        stop("Unable to reseed an empty cluster with a distinct observation.")
      }
      selected <- available[[1L]]
      updated[cluster, ] <- x[selected, ]
      used <- c(used, selected)
    }
  }
  updated
}

calculate_wcss <- function(x, assignments, centers) {
  if (length(assignments) != nrow(x) || anyNA(assignments) ||
      any(assignments != as.integer(assignments)) ||
      any(assignments < 1L | assignments > nrow(centers))) {
    stop("Assignments must contain one valid cluster ID per observation.")
  }
  sum(rowSums((x - centers[assignments, , drop = FALSE]) ^ 2))
}

select_elbow_k <- function(elbow_results, seed = default_seed) {
  required <- c("k", "wcss", "method", "status", "dataset_rows")
  if (!all(required %in% names(elbow_results))) {
    stop("Elbow results are missing columns: ", paste(setdiff(required, names(elbow_results)), collapse = ", "))
  }
  classical <- elbow_results[
    elbow_results$method == "classical" & elbow_results$status == "success",
    ,
    drop = FALSE
  ]
  classical <- classical[order(classical$k), , drop = FALSE]
  if (nrow(classical) < 3L || anyDuplicated(classical$k) ||
      any(!is.finite(classical$k)) || any(!is.finite(classical$wcss)) ||
      diff(range(classical$k)) == 0 || diff(range(classical$wcss)) == 0) {
    stop("At least three distinct successful K values with varying finite WCSS are required.")
  }
  x_scaled <- (classical$k - min(classical$k)) / diff(range(classical$k))
  y_scaled <- (classical$wcss - min(classical$wcss)) / diff(range(classical$wcss))
  first <- which.min(classical$k)
  last <- which.max(classical$k)
  delta_x <- x_scaled[[last]] - x_scaled[[first]]
  delta_y <- y_scaled[[last]] - y_scaled[[first]]
  line_distance <- abs(
    delta_y * x_scaled - delta_x * y_scaled +
      x_scaled[[last]] * y_scaled[[first]] - y_scaled[[last]] * x_scaled[[first]]
  ) / sqrt(delta_x ^ 2 + delta_y ^ 2)
  data.frame(
    selected_k = classical$k[[which.max(line_distance)]],
    selection_method = "Maximum perpendicular distance from the normalized endpoint line",
    dataset_rows = max(classical$dataset_rows),
    seed = seed,
    stringsAsFactors = FALSE
  )
}

write_method_result <- function(
    output_dir, method, data, x, assignments, centers, initial, elapsed,
    iterations, backend) {
  if (any(!is.finite(centers))) {
    stop(method, " produced non-finite centroids.")
  }
  if (length(assignments) != nrow(x) || anyNA(assignments) ||
      any(assignments < 1L | assignments > nrow(centers))) {
    stop(method, " did not produce exactly one valid cluster assignment per row.")
  }
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  cluster_sizes <- as.data.frame(table(factor(assignments, levels = seq_len(nrow(centers)))))
  names(cluster_sizes) <- c("cluster", "observations")
  cluster_sizes$cluster <- as.integer(as.character(cluster_sizes$cluster))
  write.csv(cluster_sizes, file.path(output_dir, paste0(method, "_cluster_sizes.csv")), row.names = FALSE)
  write.csv(
    data.frame(record_id = data$record_id, cluster = as.integer(assignments)),
    file.path(output_dir, paste0(method, "_assignments.csv")),
    row.names = FALSE
  )
  write.csv(
    data.frame(cluster = seq_len(nrow(centers)), centers, check.names = FALSE),
    file.path(output_dir, paste0(method, "_centroids.csv")),
    row.names = FALSE
  )
  write.csv(
    data.frame(cluster = seq_len(nrow(initial)), initial, check.names = FALSE),
    file.path(output_dir, "initial_centroids.csv"),
    row.names = FALSE
  )
  metrics <- data.frame(
    method = method,
    rows = nrow(x),
    clusters = nrow(centers),
    iterations = iterations,
    elapsed_seconds = elapsed,
    wcss = calculate_wcss(x, assignments, centers),
    backend = backend,
    status = "success",
    stringsAsFactors = FALSE
  )
  write.csv(metrics, file.path(output_dir, paste0(method, "_metrics.csv")), row.names = FALSE)
  metrics
}

write_centroid_history <- function(path, history) {
  if (length(history) == 0L) {
    stop("Centroid history cannot be empty.")
  }
  rows <- lapply(seq_along(history), function(iteration) {
    centers <- history[[iteration]]
    data.frame(
      iteration = iteration,
      cluster = seq_len(nrow(centers)),
      centers,
      check.names = FALSE
    )
  })
  write.csv(do.call(rbind, rows), path, row.names = FALSE)
}

