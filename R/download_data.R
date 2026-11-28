args <- commandArgs(trailingOnly = TRUE)
output <- if (length(args) >= 1L) args[[1L]] else "data/raw/Mall_Customers.csv"
url <- "https://raw.githubusercontent.com/abcom-mltutorials/mall/main/Mall_Customers.csv"

dir.create(dirname(output), recursive = TRUE, showWarnings = FALSE)
download.file(url, output, mode = "wb", quiet = FALSE)

data <- read.csv(output, check.names = FALSE)
required <- c("CustomerID", "Gender", "Age", "Annual Income (k$)", "Spending Score (1-100)")
if (!all(required %in% names(data)) || nrow(data) == 0L) {
  stop("Downloaded file does not match the expected Mall Customers schema: ", output)
}

message("Saved ", nrow(data), " Mall Customers rows to ", output)

