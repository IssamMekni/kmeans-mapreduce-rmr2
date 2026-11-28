required_packages <- c("rmr2", "ggplot2")
missing <- required_packages[!vapply(required_packages, requireNamespace, logical(1L), quietly = TRUE)]
if (length(missing) > 0L) {
  stop("Missing R packages: ", paste(missing, collapse = ", "))
}

hadoop_cmd <- Sys.getenv("HADOOP_CMD", unset = "hadoop")
streaming_jar <- Sys.getenv("HADOOP_STREAMING")
if (!nzchar(streaming_jar) || !file.exists(streaming_jar)) {
  stop("HADOOP_STREAMING must point to an existing Hadoop Streaming JAR.")
}
status <- system2(hadoop_cmd, "version", stdout = TRUE, stderr = TRUE)
if (!identical(attr(status, "status"), NULL) && attr(status, "status") != 0L) {
  stop("Hadoop command failed: ", paste(status, collapse = "\n"))
}

run_smoke_test <- function() {
  rmr2::rmr.options(backend = "hadoop")
  input <- rmr2::to.dfs(c("cat", "cat", "dog"))
  on.exit(rmr2::dfs.rmr(input), add = TRUE)
  output <- rmr2::mapreduce(
    input = input,
    map = function(key, value) rmr2::keyval(value, 1L),
    reduce = function(words, counts) {
      unique_words <- unique(words)
      totals <- vapply(unique_words, function(word) sum(counts[words == word]), numeric(1L))
      rmr2::keyval(unique_words, totals)
    },
    vectorized.reduce = TRUE,
    input.format = "native",
    output.format = "native",
    verbose = FALSE
  )
  on.exit(rmr2::dfs.rmr(output), add = TRUE)
  counts <- rmr2::from.dfs(output)
  observed <- setNames(as.integer(unlist(rmr2::values(counts))), as.character(rmr2::keys(counts)))
  expected <- c(cat = 2L, dog = 1L)
  if (!setequal(names(observed), names(expected)) ||
      anyNA(observed[names(expected)]) ||
      any(observed[names(expected)] != expected)) {
    stop("The rmr2/Hadoop smoke test returned unexpected word counts.")
  }
}

run_kmeans_smoke_test <- function() {
  source("R/common.R")
  source("R/kmeans_classic.R")
  source("R/kmeans_mapreduce.R")
  set.seed(101L)
  centers <- rbind(rep(-2, length(feature_columns)), rep(2, length(feature_columns)))
  x <- rbind(
    matrix(rnorm(40L * length(feature_columns), mean = -2, sd = 0.1), ncol = length(feature_columns)),
    matrix(rnorm(40L * length(feature_columns), mean = 2, sd = 0.1), ncol = length(feature_columns))
  )
  colnames(x) <- feature_columns
  colnames(centers) <- feature_columns
  data <- data.frame(record_id = seq_len(nrow(x)), x, check.names = FALSE)
  input_path <- tempfile(fileext = ".csv")
  output_dir <- tempfile("rmr2-kmeans-smoke-")
  write.csv(data, input_path, row.names = FALSE)
  on.exit(unlink(c(input_path, output_dir), recursive = TRUE), add = TRUE)
  metrics <- run_mapreduce_kmeans(
    input_path,
    output_dir,
    k = 2L,
    initial = centers,
    max_iterations = 10L
  )
  if (metrics$status != "success" || !is.finite(metrics$wcss) ||
      metrics$rows != nrow(x) || metrics$clusters != 2L) {
    stop("The MapReduce K-means smoke test returned invalid metrics.")
  }
  assignments <- read.csv(file.path(output_dir, "mapreduce_assignments.csv"))
  if (nrow(assignments) != nrow(x) || anyNA(assignments$cluster) ||
      any(!assignments$cluster %in% 1:2)) {
    stop("The MapReduce K-means smoke test returned invalid assignments.")
  }
  mapreduce_centers <- as.matrix(read.csv(
    file.path(output_dir, "mapreduce_centroids.csv"),
    check.names = FALSE
  )[, feature_columns, drop = FALSE])
  if (any(!is.finite(mapreduce_centers)) || sum(tabulate(assignments$cluster, nbins = 2L)) != nrow(x)) {
    stop("The MapReduce K-means smoke test returned non-finite centroids or invalid cluster sizes.")
  }
  classic <- run_classic_kmeans(
    input_path,
    output_dir,
    k = 2L,
    initial = centers,
    max_iterations = 10L
  )
  classic_assignments <- read.csv(file.path(output_dir, "classical_assignments.csv"))$cluster
  if (any(classic_assignments != assignments$cluster) ||
      abs(classic$wcss - metrics$wcss) > 1e-8) {
    stop("Classical and MapReduce K-means disagree on the deterministic smoke dataset.")
  }
}

run_smoke_test()
run_kmeans_smoke_test()
message(
  "Environment verified: R ", getRversion(),
  ", Hadoop ", paste(status, collapse = " "),
  ", rmr2 ", utils::packageVersion("rmr2"),
  "; word-count and K-means MapReduce smoke tests passed."
)
