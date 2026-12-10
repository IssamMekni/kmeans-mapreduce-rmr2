args <- commandArgs(trailingOnly = TRUE)
input <- if (length(args) >= 1L) args[[1L]] else "data/raw/household_power_consumption.txt"
output_dir <- if (length(args) >= 2L) args[[2L]] else "plots/dataset"

source("R/common.R")
if (!file.exists(input)) {
  stop("Raw UCI dataset not found: ", input, ". Run Rscript R/download_data.R first.")
}
if (!requireNamespace("ggplot2", quietly = TRUE)) {
  stop("Package 'ggplot2' is required for dataset exploration plots.")
}
data <- utils::read.table(
  input,
  header = TRUE,
  sep = ";",
  dec = ".",
  na.strings = "?",
  colClasses = c("character", "character", rep("numeric", length(feature_columns))),
  check.names = FALSE,
  quote = "",
  comment.char = "",
  fill = FALSE
)
if (!identical(names(data), c("Date", "Time", feature_columns))) {
  stop("The raw dataset does not have the expected nine columns.")
}
features <- data[, feature_columns, drop = FALSE]
profile <- data.frame(
  column = names(data),
  data_type = vapply(data, function(column) paste(class(column), collapse = "/"), character(1L)),
  missing_values = vapply(data, function(column) sum(is.na(column)), integer(1L)),
  stringsAsFactors = FALSE
)
dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)
write.csv(profile, "data/processed/dataset_profile.csv", row.names = FALSE)
parsed_dates <- as.Date(data$Date, format = "%d/%m/%Y")
write.csv(
  data.frame(
    rows = nrow(data),
    columns = ncol(data),
    column_names = paste(names(data), collapse = ", "),
    first_date = min(parsed_dates, na.rm = TRUE),
    last_date = max(parsed_dates, na.rm = TRUE),
    stringsAsFactors = FALSE
  ),
  "data/processed/dataset_overview.csv",
  row.names = FALSE
)

numeric_summary <- do.call(rbind, lapply(feature_columns, function(feature) {
  values <- features[[feature]]
  data.frame(
    feature = feature,
    count = sum(is.finite(values)),
    missing = sum(is.na(values)),
    minimum = min(values, na.rm = TRUE),
    maximum = max(values, na.rm = TRUE),
    mean = mean(values, na.rm = TRUE),
    standard_deviation = stats::sd(values, na.rm = TRUE),
    stringsAsFactors = FALSE
  )
}))
write.csv(numeric_summary, "data/processed/dataset_statistics.csv", row.names = FALSE)
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

missing_plot <- ggplot2::ggplot(profile[profile$column %in% feature_columns, ], ggplot2::aes(x = column, y = missing_values)) +
  ggplot2::geom_col(fill = "#35618f") +
  ggplot2::labs(title = "Missing values by measurement feature", x = "Feature", y = "Missing observations") +
  ggplot2::theme_minimal() +
  ggplot2::theme(axis.text.x = ggplot2::element_text(angle = 35, hjust = 1))
ggplot2::ggsave(file.path(output_dir, "missing_values.png"), missing_plot, width = 9, height = 5)

plot_sample_size <- min(nrow(features), 200000L)
set.seed(2024L)
plot_rows <- if (plot_sample_size < nrow(features)) sample.int(nrow(features), plot_sample_size) else seq_len(nrow(features))
long_features <- utils::stack(features[plot_rows, , drop = FALSE])
histogram_plot <- ggplot2::ggplot(long_features, ggplot2::aes(x = values)) +
  ggplot2::geom_histogram(bins = 50, fill = "#4682b4", color = "white", na.rm = TRUE) +
  ggplot2::facet_wrap(~ind, scales = "free", ncol = 2) +
  ggplot2::labs(
    title = paste("Raw measurement distributions (sample of", plot_sample_size, "rows)"),
    x = "Measurement value",
    y = "Frequency"
  ) +
  ggplot2::theme_minimal()
ggplot2::ggsave(file.path(output_dir, "feature_histograms.png"), histogram_plot, width = 10, height = 12)

correlation <- stats::cor(features, use = "pairwise.complete.obs")
correlation_data <- expand.grid(
  feature_x = rownames(correlation),
  feature_y = colnames(correlation),
  stringsAsFactors = FALSE
)
correlation_data$value <- as.vector(correlation)
correlation_plot <- ggplot2::ggplot(correlation_data, ggplot2::aes(x = feature_x, y = feature_y, fill = value)) +
  ggplot2::geom_tile() +
  ggplot2::scale_fill_gradient2(low = "#b2182b", mid = "white", high = "#2166ac", limits = c(-1, 1)) +
  ggplot2::labs(title = "Measurement feature correlations", x = NULL, y = NULL, fill = "Pearson r") +
  ggplot2::theme_minimal() +
  ggplot2::theme(axis.text.x = ggplot2::element_text(angle = 35, hjust = 1))
ggplot2::ggsave(file.path(output_dir, "correlation_heatmap.png"), correlation_plot, width = 9, height = 7)

boxplot_data <- utils::stack(features[plot_rows, , drop = FALSE])
boxplot_plot <- ggplot2::ggplot(boxplot_data, ggplot2::aes(x = ind, y = values)) +
  ggplot2::geom_boxplot(outlier.alpha = 0.15, na.rm = TRUE) +
  ggplot2::facet_wrap(~ind, scales = "free", ncol = 2) +
  ggplot2::labs(title = "Raw feature boxplots", x = "Feature", y = "Measurement value") +
  ggplot2::theme_minimal() +
  ggplot2::theme(axis.text.x = ggplot2::element_blank(), axis.ticks.x = ggplot2::element_blank())
ggplot2::ggsave(file.path(output_dir, "feature_boxplots.png"), boxplot_plot, width = 10, height = 12)
plot_features <- features[plot_rows, , drop = FALSE]
valid_plot_rows <- complete.cases(plot_features) &
  apply(plot_features, 1L, function(row) all(is.finite(row)))
plot_features <- as.matrix(plot_features[valid_plot_rows, , drop = FALSE])
feature_means <- vapply(features, mean, numeric(1L), na.rm = TRUE)
feature_scales <- vapply(features, stats::sd, numeric(1L), na.rm = TRUE)
standardized_plot <- sweep(sweep(plot_features, 2L, feature_means, "-"), 2L, feature_scales, "/")
standardized_long <- utils::stack(as.data.frame(standardized_plot))
standardized_boxplot <- ggplot2::ggplot(standardized_long, ggplot2::aes(x = ind, y = values)) +
  ggplot2::geom_boxplot(outlier.alpha = 0.15) +
  ggplot2::facet_wrap(~ind, ncol = 2) +
  ggplot2::labs(title = "Standardized feature boxplots", x = "Feature", y = "Z-score") +
  ggplot2::theme_minimal() +
  ggplot2::theme(axis.text.x = ggplot2::element_blank(), axis.ticks.x = ggplot2::element_blank())
ggplot2::ggsave(file.path(output_dir, "standardized_boxplots.png"), standardized_boxplot, width = 10, height = 12)
message("Profiled ", nrow(data), " rows and ", ncol(data), " columns; exploration plots are in ", output_dir)
