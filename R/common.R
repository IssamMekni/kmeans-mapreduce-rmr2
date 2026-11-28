feature_columns <- c("Age", "Annual_Income", "Spending_Score")

read_benchmark_data <- function(path) {
  if (!file.exists(path)) {
    stop("Benchmark data not found: ", path)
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
  list(data = data, x = x)
}

initial_centers <- function(x, k, seed) {
  if (k < 1L || k > nrow(x)) {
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

calculate_wcss <- function(x, assignments, centers) {
  sum(rowSums((x - centers[assignments, , drop = FALSE]) ^ 2))
}

adjusted_rand_index <- function(left, right) {
  if (length(left) != length(right) || length(left) < 2L) {
    stop("Adjusted Rand index requires two label vectors of equal length, with at least two rows.")
  }
  contingency <- table(left, right)
  choose_two <- function(counts) sum(counts * (counts - 1) / 2)
  cell_pairs <- choose_two(contingency)
  row_pairs <- choose_two(rowSums(contingency))
  column_pairs <- choose_two(colSums(contingency))
  total_pairs <- length(left) * (length(left) - 1) / 2
  expected <- row_pairs * column_pairs / total_pairs
  maximum <- (row_pairs + column_pairs) / 2
  denominator <- maximum - expected
  if (denominator == 0) {
    return(as.numeric(cell_pairs == maximum))
  }
  (cell_pairs - expected) / denominator
}

write_method_result <- function(output_dir, method, data, x, assignments, centers, elapsed, iterations) {
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  assignments_path <- file.path(output_dir, paste0(method, "_assignments.csv"))
  centroids_path <- file.path(output_dir, paste0(method, "_centroids.csv"))
  metrics_path <- file.path(output_dir, paste0(method, "_metrics.csv"))

  write.csv(
    data.frame(record_id = data$record_id, cluster = as.integer(assignments)),
    assignments_path,
    row.names = FALSE
  )
  write.csv(
    data.frame(cluster = seq_len(nrow(centers)), centers, check.names = FALSE),
    centroids_path,
    row.names = FALSE
  )
  metrics <- data.frame(
    method = method,
    rows = nrow(x),
    clusters = nrow(centers),
    iterations = iterations,
    elapsed_seconds = elapsed,
    wcss = calculate_wcss(x, assignments, centers)
  )
  write.csv(metrics, metrics_path, row.names = FALSE)
  metrics
}

