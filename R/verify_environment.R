required_packages <- c("rmr2", "ggplot2")
missing <- required_packages[!vapply(required_packages, requireNamespace, logical(1L), quietly = TRUE)]
if (length(missing) > 0L) {
  stop("Missing R packages: ", paste(missing, collapse = ", "))
}

hadoop_cmd <- Sys.getenv("HADOOP_CMD", unset = "hadoop")
streaming_jar <- Sys.getenv("HADOOP_STREAMING")
if (!nzchar(streaming_jar) || !file.exists(streaming_jar)) {
  stop("HADOOP_STREAMING must point to an existing Hadoop Streaming JAR.")
}
status <- system2(hadoop_cmd, "version", stdout = TRUE, stderr = TRUE)
if (!identical(attr(status, "status"), NULL) && attr(status, "status") != 0L) {
  stop("Hadoop command failed: ", paste(status, collapse = "\n"))
}

run_smoke_test <- function() {
  rmr2::rmr.options(backend = "hadoop")
  input <- rmr2::to.dfs(c("cat", "cat", "dog"))
  on.exit(rmr2::dfs.rmr(input), add = TRUE)
  output <- rmr2::mapreduce(
    input = input,
    map = function(key, value) rmr2::keyval(value, 1L),
    reduce = function(words, counts) {
      unique_words <- unique(words)
      totals <- vapply(unique_words, function(word) sum(counts[words == word]), numeric(1L))
      rmr2::keyval(unique_words, totals)
    },
    vectorized.reduce = TRUE,
    input.format = "native",
    output.format = "native",
    verbose = FALSE
  )
  on.exit(rmr2::dfs.rmr(output), add = TRUE)
  counts <- rmr2::from.dfs(output)
  observed <- setNames(as.integer(unlist(rmr2::values(counts))), as.character(rmr2::keys(counts)))
  expected <- c(cat = 2L, dog = 1L)
  if (!setequal(names(observed), names(expected)) ||
      anyNA(observed[names(expected)]) ||
      any(observed[names(expected)] != expected)) {
    stop("The rmr2/Hadoop smoke test returned unexpected word counts.")
  }
}

run_smoke_test()
message("Environment verified: R ", getRversion(), ", Hadoop ", paste(status, collapse = " "), ", rmr2 MapReduce job passed.")

