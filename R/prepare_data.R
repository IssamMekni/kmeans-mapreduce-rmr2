args <- commandArgs(trailingOnly = TRUE)
input <- if (length(args) >= 1L) args[[1L]] else "data/raw/household_power_consumption.txt"
output_dir <- if (length(args) >= 2L) args[[2L]] else "data/processed"

source("R/common.R")
if (!file.exists(input)) {
  stop("Raw UCI dataset not found: ", input, ". Run Rscript R/download_data.R first.")
}
raw_columns <- c("Date", "Time", feature_columns)
raw <- utils::read.table(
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
if (!identical(names(raw), raw_columns)) {
  stop("Unexpected raw dataset columns: ", paste(names(raw), collapse = ", "))
}

feature_data <- raw[, feature_columns, drop = FALSE]
finite_rows <- apply(feature_data, 1L, function(row) all(is.finite(row)))
complete_rows <- complete.cases(feature_data) & finite_rows
removed_rows <- sum(!complete_rows)
cleaned <- raw[complete_rows, , drop = FALSE]
if (nrow(cleaned) < 2L) {
  stop("Fewer than two complete, finite observations remain after cleaning.")
}

x <- as.matrix(cleaned[, feature_columns, drop = FALSE])
storage.mode(x) <- "double"
means <- colMeans(x)
scales <- apply(x, 2L, stats::sd)
if (any(!is.finite(scales) | scales == 0)) {
  stop("Cannot standardize a feature with zero or invalid standard deviation.")
}
standardized <- sweep(sweep(x, 2L, means, "-"), 2L, scales, "/")
if (any(!is.finite(standardized))) {
  stop("Standardization produced non-finite values.")
}

dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
write.csv(cleaned, file.path(output_dir, "cleaned.csv"), row.names = FALSE)
standardized_data <- data.frame(
  record_id = which(complete_rows),
  standardized,
  check.names = FALSE
)
write.csv(standardized_data, file.path(output_dir, "standardized.csv"), row.names = FALSE)
write.csv(
  data.frame(feature = names(means), mean = as.numeric(means), standard_deviation = as.numeric(scales)),
  file.path(output_dir, "scaling_parameters.csv"),
  row.names = FALSE
)
summary <- data.frame(
  input_file = normalizePath(input, mustWork = TRUE),
  rows_before_cleaning = nrow(raw),
  rows_after_cleaning = nrow(cleaned),
  rows_removed = removed_rows,
  missing_values_before_cleaning = sum(is.na(feature_data)),
  nonfinite_rows_before_cleaning = sum(!finite_rows),
  feature_count = length(feature_columns),
  missing_value_strategy = "Remove rows with any missing or non-finite selected feature",
  normalization = "Z-score using means and sample standard deviations from all cleaned observations",
  stringsAsFactors = FALSE
)
write.csv(summary, file.path(output_dir, "preprocessing_summary.csv"), row.names = FALSE)
message(
  "Prepared ", nrow(cleaned), " complete rows (removed ", removed_rows,
  " of ", nrow(raw), "); wrote cleaned and standardized datasets to ", output_dir
)

