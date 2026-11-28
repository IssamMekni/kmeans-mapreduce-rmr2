args <- commandArgs(trailingOnly = TRUE)
comparison_path <- if (length(args) >= 1L) args[[1L]] else "results/household_power/comparison.csv"
output_dir <- if (length(args) >= 2L) args[[2L]] else "plots"
standardized_path <- if (length(args) >= 3L) args[[3L]] else "data/processed/standardized.csv"
elbow_path <- if (length(args) >= 4L) args[[4L]] else "results/household_power/elbow/elbow_results.csv"
run_dir <- if (length(args) >= 5L) args[[5L]] else ""

source("R/common.R")
if (!requireNamespace("ggplot2", quietly = TRUE)) {
  stop("Package 'ggplot2' is required to create comparison charts.")
}
if (!file.exists(comparison_path)) {
  stop("Comparison table not found: ", comparison_path)
}
results <- read.csv(comparison_path, stringsAsFactors = FALSE)
required <- c("dataset", "method", "elapsed_seconds", "iterations", "wcss", "status")
if (!all(required %in% names(results))) {
  stop("Comparison table is missing required columns: ", paste(setdiff(required, names(results)), collapse = ", "))
}
results$dataset <- as.numeric(results$dataset)
successful <- results[results$status == "success", , drop = FALSE]
if (nrow(successful) == 0L) {
  stop("No successful benchmark rows are available for plotting.")
}
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
performance_dir <- file.path(output_dir, "performance")
elbow_dir <- file.path(output_dir, "elbow")
clusters_dir <- file.path(output_dir, "clusters")
for (directory in c(performance_dir, elbow_dir, clusters_dir)) {
  dir.create(directory, recursive = TRUE, showWarnings = FALSE)
}

timed <- successful[is.finite(successful$elapsed_seconds) & successful$elapsed_seconds > 0, ]
if (nrow(timed) > 0L) {
  time_plot <- ggplot2::ggplot(
    timed,
    ggplot2::aes(x = dataset, y = elapsed_seconds, color = method, group = method)
  )
  if (length(unique(timed$dataset)) > 1L) time_plot <- time_plot + ggplot2::geom_line()
  time_plot <- time_plot +
    ggplot2::geom_point() +
    ggplot2::scale_x_log10() +
    ggplot2::scale_y_log10() +
    ggplot2::labs(
      x = "Observations (log scale)",
      y = "Elapsed seconds (log scale)",
      title = "Classical and MapReduce K-means execution time",
      color = "Implementation"
    ) +
    ggplot2::theme_minimal()
  ggplot2::ggsave(file.path(performance_dir, "execution_time.png"), time_plot, width = 8, height = 5)
  ggplot2::ggsave(file.path(performance_dir, "classical_vs_mapreduce.png"), time_plot, width = 8, height = 5)
}

iteration_plot <- ggplot2::ggplot(
  successful,
  ggplot2::aes(x = dataset, y = iterations, color = method, group = method)
)
if (length(unique(successful$dataset)) > 1L) iteration_plot <- iteration_plot + ggplot2::geom_line()
iteration_plot <- iteration_plot +
  ggplot2::geom_point() +
  ggplot2::scale_x_log10() +
  ggplot2::labs(
    x = "Observations (log scale)",
    y = "Iterations to termination",
    title = "K-means iterations by dataset size",
    color = "Implementation"
  ) +
  ggplot2::theme_minimal()
ggplot2::ggsave(file.path(performance_dir, "iterations.png"), iteration_plot, width = 8, height = 5)

wcss_plot <- ggplot2::ggplot(
  successful,
  ggplot2::aes(x = dataset, y = wcss, color = method, group = method)
)
if (length(unique(successful$dataset)) > 1L) wcss_plot <- wcss_plot + ggplot2::geom_line()
wcss_plot <- wcss_plot +
  ggplot2::geom_point() +
  ggplot2::scale_x_log10() +
  ggplot2::labs(
    x = "Observations (log scale)",
    y = "Within-cluster sum of squares",
    title = "K-means WCSS comparison",
    color = "Implementation"
  ) +
  ggplot2::theme_minimal()
ggplot2::ggsave(file.path(performance_dir, "wcss_comparison.png"), wcss_plot, width = 8, height = 5)

if (file.exists(elbow_path)) {
  elbow <- read.csv(elbow_path, stringsAsFactors = FALSE)
  if (all(c("k", "wcss", "method", "status") %in% names(elbow))) {
    elbow <- elbow[elbow$status == "success", , drop = FALSE]
    elbow_plot <- ggplot2::ggplot(
      elbow,
      ggplot2::aes(x = k, y = wcss, color = method, group = method)
    ) +
      ggplot2::geom_line() +
      ggplot2::geom_point() +
      ggplot2::scale_x_continuous(breaks = sort(unique(elbow$k))) +
      ggplot2::labs(
        x = "Number of clusters (K)",
        y = "Within-cluster sum of squares",
        title = "Elbow analysis",
        color = "Implementation"
      ) +
      ggplot2::theme_minimal()
    ggplot2::ggsave(file.path(elbow_dir, "elbow_plot.png"), elbow_plot, width = 8, height = 5)
  }
}

if (!nzchar(run_dir)) {
  candidates <- successful[successful$method == "classical", "dataset"]
  if (length(candidates) > 0L) {
    run_dir <- file.path(dirname(comparison_path), paste0("rows_", max(candidates)))
  }
}
assignment_path <- file.path(run_dir, "classical_assignments.csv")
centroid_path <- file.path(run_dir, "classical_centroids.csv")
if (file.exists(assignment_path) && file.exists(centroid_path) && file.exists(standardized_path)) {
  input <- read_feature_data(standardized_path)
  assignments <- read.csv(assignment_path, stringsAsFactors = FALSE)
  centers_data <- read.csv(centroid_path, check.names = FALSE)
  rows <- match(assignments$record_id, input$data$record_id)
  if (anyNA(rows) || nrow(centers_data) < 1L) {
    stop("Cluster assignments or centroids do not match the standardized dataset.")
  }
  cluster_sizes <- as.data.frame(table(factor(assignments$cluster, levels = seq_len(nrow(centers_data)))))
  names(cluster_sizes) <- c("cluster", "observations")
  cluster_sizes$cluster <- as.integer(as.character(cluster_sizes$cluster))
  size_plot <- ggplot2::ggplot(cluster_sizes, ggplot2::aes(x = factor(cluster), y = observations, fill = factor(cluster))) +
    ggplot2::geom_col(show.legend = FALSE) +
    ggplot2::labs(title = "Cluster sizes", x = "Cluster", y = "Observations") +
    ggplot2::theme_minimal()
  ggplot2::ggsave(file.path(clusters_dir, "cluster_sizes.png"), size_plot, width = 7, height = 5)

  centroid_long <- utils::stack(as.data.frame(t(as.matrix(centers_data[, feature_columns, drop = FALSE]))))
  centroid_long$feature <- rep(feature_columns, times = nrow(centers_data))
  centroid_long$cluster <- rep(seq_len(nrow(centers_data)), each = length(feature_columns))
  centroid_plot <- ggplot2::ggplot(
    centroid_long,
    ggplot2::aes(x = feature, y = values, color = factor(cluster), group = factor(cluster))
  ) +
    ggplot2::geom_line() +
    ggplot2::geom_point() +
    ggplot2::labs(
      title = "Standardized cluster centroids across seven features",
      x = "Feature",
      y = "Centroid (standard deviations from mean)",
      color = "Cluster"
    ) +
    ggplot2::theme_minimal() +
    ggplot2::theme(axis.text.x = ggplot2::element_text(angle = 35, hjust = 1))
  ggplot2::ggsave(file.path(clusters_dir, "centroid_comparison.png"), centroid_plot, width = 10, height = 6)

  set.seed(2024L)
  plotted_rows <- rows
  if (length(plotted_rows) > 100000L) plotted_rows <- sample(plotted_rows, 100000L)
  cluster_frame <- data.frame(
    x = input$x[plotted_rows, "Global_active_power"],
    y = input$x[plotted_rows, "Voltage"],
    cluster = factor(assignments$cluster[match(input$data$record_id[plotted_rows], assignments$record_id)])
  )
  cluster_plot <- ggplot2::ggplot(cluster_frame, ggplot2::aes(x = x, y = y, color = cluster)) +
    ggplot2::geom_point(alpha = 0.45, size = 0.7) +
    ggplot2::labs(
      title = "Clusters shown in two of seven standardized dimensions",
      x = "Global active power (standardized)",
      y = "Voltage (standardized)",
      color = "Cluster"
    ) +
    ggplot2::theme_minimal()
  ggplot2::ggsave(file.path(clusters_dir, "clusters_2d.png"), cluster_plot, width = 8, height = 6)
}
message("Comparison plots are in ", output_dir)

