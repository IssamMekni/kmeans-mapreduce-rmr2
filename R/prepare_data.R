args <- commandArgs(trailingOnly = TRUE)
input <- if (length(args) >= 1L) args[[1L]] else "data/raw/Mall_Customers.csv"
output_dir <- if (length(args) >= 2L) args[[2L]] else "data/processed"
sizes_arg <- if (length(args) >= 3L) args[[3L]] else "200,1000,5000"
sizes <- as.integer(strsplit(sizes_arg, ",", fixed = TRUE)[[1L]])

if (length(sizes) == 0L || anyNA(sizes) || any(sizes < 1L)) {
  stop("Dataset sizes must be positive integers separated by commas.")
}
if (!file.exists(input)) {
  stop("Input data not found: ", input, ". Run Rscript R/download_data.R first.")
}

raw <- read.csv(input, check.names = FALSE)
required <- c("CustomerID", "Age", "Annual Income (k$)", "Spending Score (1-100)")
if (!all(required %in% names(raw))) {
  stop("Input is missing required columns: ", paste(setdiff(required, names(raw)), collapse = ", "))
}

features <- data.frame(
  Age = as.numeric(raw[["Age"]]),
  Annual_Income = as.numeric(raw[["Annual Income (k$)"]]),
  Spending_Score = as.numeric(raw[["Spending Score (1-100)"]])
)
complete <- complete.cases(features) & apply(features, 1L, function(row) all(is.finite(row)))
features <- features[complete, , drop = FALSE]
if (nrow(features) < 2L) {
  stop("At least two complete, finite customer rows are required.")
}

means <- vapply(features, mean, numeric(1L))
scales <- vapply(features, stats::sd, numeric(1L))
if (any(!is.finite(scales) | scales == 0)) {
  stop("Cannot standardize a feature with zero or invalid standard deviation.")
}
normalized <- as.data.frame(scale(features, center = means, scale = scales))
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
write.csv(
  data.frame(feature = names(means), mean = means, standard_deviation = scales),
  file.path(output_dir, "scaling.csv"),
  row.names = FALSE
)

for (size in unique(sizes)) {
  set.seed(2024L + size)
  source_rows <- sample.int(nrow(normalized), size = size, replace = size > nrow(normalized))
  benchmark <- cbind(record_id = seq_len(size), normalized[source_rows, , drop = FALSE])
  write.csv(benchmark, file.path(output_dir, paste0("mall_", size, ".csv")), row.names = FALSE)
  message("Wrote ", size, " normalized rows to ", file.path(output_dir, paste0("mall_", size, ".csv")))
}

