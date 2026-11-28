source("R/common.R")
preprocessing_path <- "data/processed/preprocessing_summary.csv"
overview_path <- "data/processed/dataset_overview.csv"
profile_path <- "data/processed/dataset_profile.csv"
statistics_path <- "data/processed/dataset_statistics.csv"
comparison_path <- "results/household_power/comparison.csv"
elbow_path <- "results/household_power/elbow/elbow_results.csv"
selected_k_path <- "results/household_power/elbow/selected_k.csv"
configuration_path <- "results/household_power/run_configuration.csv"
source_metadata_path <- "data/raw/source_metadata.csv"
report_path <- "report/REPORT.md"
if (!all(file.exists(c(
  preprocessing_path, overview_path, profile_path, statistics_path,
  comparison_path, elbow_path, selected_k_path, configuration_path, report_path
)))) {
  stop("Report inputs are incomplete; run the data, elbow, and benchmark stages first.")
}

markdown_table <- function(data, columns = names(data)) {
  data <- data[, columns, drop = FALSE]
  values <- lapply(data, function(column) {
    formatted <- as.character(column)
    formatted[is.na(formatted)] <- "not available"
    gsub("\\|", "\\\\|", formatted)
  })
  header <- paste0("| ", paste(columns, collapse = " | "), " |")
  separator <- paste0("| ", paste(rep("---", length(columns)), collapse = " | "), " |")
  body <- if (nrow(data) == 0L) {
    "| No rows |"
  } else {
    vapply(seq_len(nrow(data)), function(row) {
      paste0("| ", paste(vapply(values, `[[`, character(1L), row), collapse = " | "), " |")
    }, character(1L))
  }
  c(header, separator, body)
}

preprocessing <- read.csv(preprocessing_path, stringsAsFactors = FALSE)
overview <- read.csv(overview_path, stringsAsFactors = FALSE)
profile <- read.csv(profile_path, stringsAsFactors = FALSE)
statistics <- read.csv(statistics_path, stringsAsFactors = FALSE)
comparison <- read.csv(comparison_path, stringsAsFactors = FALSE)
elbow <- read.csv(elbow_path, stringsAsFactors = FALSE)
configuration <- read.csv(configuration_path, stringsAsFactors = FALSE)
selected_k <- read.csv(selected_k_path, stringsAsFactors = FALSE)$selected_k[[1L]]
system_info <- Sys.info()
memory_total <- "not reported"
if (file.exists("/proc/meminfo")) {
  memory_line <- grep("^MemTotal:", readLines("/proc/meminfo", warn = FALSE), value = TRUE)
  if (length(memory_line) == 1L) memory_total <- sub("^MemTotal:[[:space:]]*", "", memory_line)
}
hadoop_output <- system2(
  Sys.getenv("HADOOP_CMD", "hadoop"),
  "version",
  stdout = TRUE,
  stderr = TRUE
)
java_output <- system2("java", "-version", stdout = TRUE, stderr = TRUE)
runtime <- data.frame(
  item = c(
    "Operating system", "R version", "Java version", "Hadoop version",
    "Hadoop Streaming JAR", "Available physical CPU cores",
    "Reported physical memory", "ggplot2 version", "rmr2 version",
    "Configured MapReduce backend"
  ),
  value = c(
    paste(system_info[["sysname"]], system_info[["release"]], system_info[["machine"]]),
    as.character(getRversion()),
    paste(head(java_output, 1L), collapse = ""),
    paste(head(hadoop_output, 1L), collapse = ""),
    Sys.getenv("HADOOP_STREAMING", "not reported"),
    as.character(parallel::detectCores(logical = FALSE)),
    memory_total,
    as.character(utils::packageVersion("ggplot2")),
    if (requireNamespace("rmr2", quietly = TRUE)) as.character(utils::packageVersion("rmr2")) else "not installed",
    Sys.getenv("RMR2_BACKEND", "hadoop")
  ),
  stringsAsFactors = FALSE
)

result_lines <- c(
  "### Environment recorded by the run",
  markdown_table(runtime),
  "",
  "### Preprocessing counts",
  markdown_table(preprocessing, c("rows_before_cleaning", "rows_after_cleaning", "rows_removed", "feature_count", "missing_value_strategy")),
  "",
  "### Dataset source and run configuration",
  if (file.exists(source_metadata_path)) {
    markdown_table(read.csv(source_metadata_path, stringsAsFactors = FALSE))
  } else {
    "UCI source metadata is unavailable."
  },
  markdown_table(configuration),
  "",
  paste0(
    "This recorded run evaluated K=", min(elbow$k, na.rm = TRUE), " through K=",
    max(elbow$k, na.rm = TRUE), " using ", max(elbow$dataset_rows, na.rm = TRUE),
    " observations for elbow analysis. The benchmark matrix requested: ",
    configuration$requested_sizes[[1L]], "."
  ),
  "",
  paste0("The normalized endpoint-line heuristic selected **K = ", selected_k, "**. Review the elbow curve before treating this as a substantive modeling choice."),
  "",
  "### Elbow measurements",
  markdown_table(elbow, intersect(c("k", "method", "dataset_rows", "iterations", "elapsed_seconds", "wcss", "backend", "status"), names(elbow)))
)

successful_classical <- comparison[
  comparison$method == "classical" & comparison$status == "success",
  ,
  drop = FALSE
]
centroid_lines <- character()
if (nrow(successful_classical) > 0L) {
  selected_rows <- max(successful_classical$rows)
  run_dir <- file.path("results/household_power", paste0("rows_", selected_rows))
  centroid_path <- file.path(run_dir, "classical_centroids.csv")
  assignment_path <- file.path(run_dir, "classical_assignments.csv")
  if (file.exists(centroid_path) && file.exists(assignment_path)) {
    centroids <- read.csv(centroid_path, check.names = FALSE)
    assignments <- read.csv(assignment_path)
    sizes <- as.data.frame(table(factor(assignments$cluster, levels = centroids$cluster)))
    names(sizes) <- c("cluster", "observations")
    center_values <- as.matrix(centroids[, feature_columns, drop = FALSE])
    centroid_interpretation <- vapply(seq_len(nrow(center_values)), function(cluster) {
      highest <- which.max(center_values[cluster, ])
      lowest <- which.min(center_values[cluster, ])
      paste0(
        "Cluster ", cluster, " (", sizes$observations[[cluster]],
        " observations) has its highest standardized centroid on `",
        feature_columns[[highest]], "` (", format(center_values[cluster, highest], digits = 3),
        ") and lowest on `", feature_columns[[lowest]], "` (",
        format(center_values[cluster, lowest], digits = 3), ")."
      )
    }, character(1L))
    centroid_lines <- c(
      paste0("### Largest successful classical run: ", selected_rows, " observations"),
      "Centroids are expressed in standardized feature units.",
      markdown_table(centroids),
      "",
      "Cluster membership counts:",
      markdown_table(sizes),
      "",
      "Descriptive centroid reading (standardized feature coordinates):",
      centroid_interpretation
    )
  }
}
result_lines <- c(result_lines, "", centroid_lines)

comparison_columns <- intersect(
  c("dataset", "method", "rows", "clusters", "iterations", "elapsed_seconds", "elapsed_sd_seconds", "wcss", "centroid_rmse", "wcss_difference", "backend", "status", "converged", "error"),
  names(comparison)
)
performance_lines <- c(
  paste0(
    "The measured benchmark rows cover dataset size(s): ",
    paste(sort(unique(comparison$rows)), collapse = ", "),
    ". This is the executed matrix, not an assertion that all default sizes completed."
  ),
  "",
  markdown_table(comparison, comparison_columns),
  "",
  "A backend value of `rmr2/hadoop` identifies Hadoop Streaming; this project container uses Hadoop local mode unless separately configured for a cluster."
)
data_profile_lines <- c(
  "Dataset overview:",
  markdown_table(overview),
  "",
  "Column names, R data types, and missing-value counts:",
  markdown_table(profile),
  "",
  "Seven-feature descriptive statistics (computed from all parsed raw records):",
  markdown_table(statistics)
)

lines <- readLines(report_path, warn = FALSE)
replace_block <- function(text, start_marker, end_marker, body) {
  start <- match(start_marker, text)
  end <- match(end_marker, text)
  if (is.na(start) || is.na(end) || end <= start) {
    stop("Report is missing or has invalid generated-section markers: ", start_marker)
  }
  c(text[seq_len(start)], "", body, "", text[end:length(text)])
}
lines <- replace_block(
  lines,
  "<!-- GENERATED DATA PROFILE START -->",
  "<!-- GENERATED DATA PROFILE END -->",
  data_profile_lines
)
lines <- replace_block(lines, "<!-- GENERATED RESULTS START -->", "<!-- GENERATED RESULTS END -->", result_lines)
lines <- replace_block(lines, "<!-- GENERATED PERFORMANCE START -->", "<!-- GENERATED PERFORMANCE END -->", performance_lines)
writeLines(lines, report_path)
message("Updated measured results and actual environment details in ", report_path)
