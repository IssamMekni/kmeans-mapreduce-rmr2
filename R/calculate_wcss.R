args <- commandArgs(trailingOnly = TRUE)
data_path <- if (length(args) >= 1L) args[[1L]] else "data/processed/standardized.csv"
assignment_path <- if (length(args) >= 2L) args[[2L]] else "results/household_power/mapreduce/mapreduce_assignments.csv"
centroid_path <- if (length(args) >= 3L) args[[3L]] else "results/household_power/mapreduce/mapreduce_centroids.csv"

source("R/common.R")
input <- read_feature_data(data_path)
if (!file.exists(assignment_path) || !file.exists(centroid_path)) {
  stop("Assignment and centroid CSV files must both exist.")
}
assignments <- read.csv(assignment_path, stringsAsFactors = FALSE)
centers_data <- read.csv(centroid_path, check.names = FALSE)
if (!all(c("record_id", "cluster") %in% names(assignments)) ||
    !all(feature_columns %in% names(centers_data)) ||
    !identical(as.numeric(assignments$record_id), as.numeric(input$data$record_id))) {
  stop("Assignments and centroids do not match the supplied standardized data.")
}
centers <- as.matrix(centers_data[, feature_columns, drop = FALSE])
storage.mode(centers) <- "double"
wcss <- calculate_wcss(input$x, as.integer(assignments$cluster), centers)
result <- data.frame(rows = nrow(input$x), clusters = nrow(centers), wcss = wcss)
print(result)
if (length(args) >= 4L) {
  write.csv(result, args[[4L]], row.names = FALSE)
}
