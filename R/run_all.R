run_stage <- function(script, arguments = character()) {
  executable <- file.path(R.home("bin"), "Rscript")
  status <- system2(executable, c(script, arguments))
  if (!identical(status, 0L)) {
    stop("Pipeline stage failed (exit ", status, "): ", script)
  }
}

run_stage("R/download_data.R")
run_stage("R/inspect_data.R")
run_stage("R/prepare_data.R")
results_dir <- "results/household_power"
elbow_rows <- Sys.getenv("ELBOW_ROWS", "10000")
elbow_max_k <- Sys.getenv("ELBOW_MAX_K", "10")
run_stage("R/elbow_analysis.R", c("data/processed/standardized.csv", file.path(results_dir, "elbow"), elbow_rows, elbow_max_k))

selected_k_file <- file.path(results_dir, "elbow", "selected_k.csv")
if (!file.exists(selected_k_file)) {
  stop("Elbow selection was not produced; inspect the configured elbow_results.csv.")
}
selected_k <- read.csv(selected_k_file)$selected_k[[1L]]
benchmark_sizes <- Sys.getenv("BENCHMARK_SIZES", "1000,10000,100000,500000,1000000,full")
repetitions <- Sys.getenv("BENCHMARK_REPETITIONS", "3")
run_stage(
  "R/run_benchmarks.R",
  c("data/processed/standardized.csv", results_dir, as.character(selected_k), "42", benchmark_sizes, repetitions)
)
run_stage(
  "R/plot_results.R",
  c(
    file.path(results_dir, "comparison.csv"), "plots", "data/processed/standardized.csv",
    file.path(results_dir, "elbow", "elbow_results.csv")
  )
)
run_stage("R/render_report.R")
message("All configured pipeline stages completed. Selected K = ", selected_k)
