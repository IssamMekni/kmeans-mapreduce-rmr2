args <- commandArgs(trailingOnly = TRUE)
input <- if (length(args) >= 1L) args[[1L]] else "results/household_power/elbow/elbow_results.csv"
output <- if (length(args) >= 2L) args[[2L]] else "results/household_power/elbow/selected_k.csv"
seed <- if (length(args) >= 3L) as.integer(args[[3L]]) else 42L

source("R/common.R")
if (!file.exists(input)) {
  stop("Elbow results not found: ", input)
}
results <- read.csv(input, stringsAsFactors = FALSE)
selection <- select_elbow_k(results, seed)
dir.create(dirname(output), recursive = TRUE, showWarnings = FALSE)
write.csv(selection, output, row.names = FALSE)
message("Selected K = ", selection$selected_k, " using the normalized endpoint-line heuristic.")
