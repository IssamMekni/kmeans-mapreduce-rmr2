args <- commandArgs(trailingOnly = TRUE)
input <- if (length(args) >= 1L) args[[1L]] else "results/comparison.csv"
output_dir <- if (length(args) >= 2L) args[[2L]] else dirname(input)

if (!requireNamespace("ggplot2", quietly = TRUE)) {
  stop("Package 'ggplot2' is required to create comparison charts.")
}
if (!file.exists(input)) {
  stop("Comparison table not found: ", input)
}

results <- read.csv(input, stringsAsFactors = FALSE)
required <- c("dataset", "method", "elapsed_seconds", "wcss")
if (!all(required %in% names(results))) {
  stop("Comparison table is missing required columns: ", paste(setdiff(required, names(results)), collapse = ", "))
}
if (anyNA(results$elapsed_seconds)) {
  stop("Elapsed time is missing; rerun the Hadoop benchmarks before plotting.")
}
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

time_plot <- ggplot2::ggplot(
  results,
  ggplot2::aes(x = as.numeric(dataset), y = elapsed_seconds, color = method, group = method)
) +
  ggplot2::geom_line() +
  ggplot2::geom_point() +
  ggplot2::scale_x_continuous(trans = "log10") +
  ggplot2::scale_y_continuous(trans = "log10") +
  ggplot2::labs(x = "Rows (log scale)", y = "Elapsed seconds (log scale)", title = "K-means execution time") +
  ggplot2::theme_minimal()
ggplot2::ggsave(file.path(output_dir, "execution_time.png"), time_plot, width = 8, height = 5)

wcss_plot <- ggplot2::ggplot(
  results,
  ggplot2::aes(x = as.numeric(dataset), y = wcss, color = method, group = method)
) +
  ggplot2::geom_line() +
  ggplot2::geom_point() +
  ggplot2::scale_x_continuous(trans = "log10") +
  ggplot2::labs(x = "Rows (log scale)", y = "Within-cluster sum of squares", title = "K-means WCSS") +
  ggplot2::theme_minimal()
ggplot2::ggsave(file.path(output_dir, "wcss.png"), wcss_plot, width = 8, height = 5)

