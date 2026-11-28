args <- commandArgs(trailingOnly = TRUE)
input_dir <- if (length(args) >= 1L) args[[1L]] else "data/processed"
output_dir <- if (length(args) >= 2L) args[[2L]] else "results"
k <- if (length(args) >= 3L) as.integer(args[[3L]]) else 5L
seed <- if (length(args) >= 4L) as.integer(args[[4L]]) else 42L

source("R/common.R")
source("R/kmeans_classic.R")
source("R/kmeans_mapreduce.R")

if (is.na(k) || is.na(seed) || k < 1L) {
  stop("Cluster count and seed must be valid integers; cluster count must be positive.")
}
datasets <- sort(list.files(input_dir, pattern = "^mall_[0-9]+\\.csv$", full.names = TRUE))
if (length(datasets) == 0L) {
  stop("No mall_<size>.csv benchmark datasets found in ", input_dir, ". Run Rscript R/prepare_data.R first.")
}

dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
comparisons <- list()
for (path in datasets) {
  size_label <- sub("^mall_([0-9]+)\\.csv$", "\\1", basename(path))
  input <- read_benchmark_data(path)
  if (nrow(input$x) < k) {
    stop("Dataset ", basename(path), " has fewer rows than the requested cluster count.")
  }

  dataset_output <- file.path(output_dir, paste0("mall_", size_label))
  classic <- run_classic_kmeans(path, dataset_output, k, seed)
  classic$dataset <- size_label
  distributed <- run_mapreduce_kmeans(path, dataset_output, k, seed)
  distributed$dataset <- size_label
  classic_assignments <- read.csv(file.path(dataset_output, "classical_assignments.csv"))$cluster
  mapreduce_assignments <- read.csv(file.path(dataset_output, "mapreduce_assignments.csv"))$cluster
  agreement <- adjusted_rand_index(classic_assignments, mapreduce_assignments)
  classic$adjusted_rand_index <- agreement
  distributed$adjusted_rand_index <- agreement
  comparisons[[length(comparisons) + 1L]] <- rbind(classic, distributed)
  message("Completed benchmark for ", size_label, " rows.")
}

comparison <- do.call(rbind, comparisons)
comparison <- comparison[, c("dataset", "method", "rows", "clusters", "iterations", "elapsed_seconds", "wcss", "adjusted_rand_index")]
write.csv(comparison, file.path(output_dir, "comparison.csv"), row.names = FALSE)
print(comparison)

