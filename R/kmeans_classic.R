run_classic_kmeans <- function(
    data_path,
    output_dir,
    k,
    seed,
    max_iterations = 100L,
    repetitions = 10L) {
  source("R/common.R")
  input <- read_benchmark_data(data_path)
  x <- input$x
  centers <- initial_centers(x, k, seed)

  started <- proc.time()[["elapsed"]]
  for (repetition in seq_len(repetitions)) {
    fit <- stats::kmeans(
      x,
      centers = centers,
      iter.max = max_iterations,
      algorithm = "Lloyd"
    )
  }
  elapsed <- (proc.time()[["elapsed"]] - started) / repetitions

  write_method_result(
    output_dir, "classical", input$data, x, fit$cluster, fit$centers,
    elapsed, fit$iter
  )
}

