args <- commandArgs(trailingOnly = TRUE)
raw_dir <- if (length(args) >= 1L) args[[1L]] else "data/raw"
archive <- file.path(raw_dir, "individual-household-electric-power-consumption.zip")
source_url <- paste0(
  "https://archive.ics.uci.edu/static/public/235/",
  "individual+household+electric+power+consumption.zip"
)
dataset_file <- "household_power_consumption.txt"

dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
if (!file.exists(archive)) {
  temporary_archive <- tempfile(pattern = "uci-household-power-", tmpdir = raw_dir)
  download_date <- format(as.Date(Sys.time(), tz = "UTC"), "%Y-%m-%d")
  download.file(source_url, temporary_archive, mode = "wb", quiet = FALSE)
  if (!file.exists(temporary_archive) || file.info(temporary_archive)$size <= 0) {
    unlink(temporary_archive)
    stop("The UCI download did not produce a non-empty archive.")
  }
  if (!file.rename(temporary_archive, archive)) {
    unlink(temporary_archive)
    stop("Could not preserve the downloaded archive at ", archive)
  }
} else {
  download_date <- NULL
  message("Preserving existing raw archive: ", archive)
}

archive_info <- file.info(archive)
if (is.na(archive_info$size) || archive_info$size <= 0) {
  stop("Downloaded archive is empty or unreadable: ", archive)
}
archive_md5 <- unname(tools::md5sum(archive))
previous_metadata_path <- file.path(raw_dir, "source_metadata.csv")
if (is.null(download_date) && file.exists(previous_metadata_path)) {
  previous_metadata <- read.csv(previous_metadata_path, stringsAsFactors = FALSE)
  if (all(c("archive_md5", "download_date_utc") %in% names(previous_metadata)) &&
      nrow(previous_metadata) > 0L &&
      identical(previous_metadata$archive_md5[[1L]], archive_md5)) {
    download_date <- previous_metadata$download_date_utc[[1L]]
  }
}
if (is.null(download_date)) {
  download_date <- "not recorded (archive already existed)"
}
listing <- utils::unzip(archive, list = TRUE)
member <- listing$Name[basename(listing$Name) == dataset_file]
if (length(member) != 1L) {
  stop("Expected exactly one ", dataset_file, " inside the UCI archive.")
}

dataset_path <- file.path(raw_dir, dataset_file)
if (!file.exists(dataset_path)) {
  extraction_dir <- tempfile(pattern = "uci-household-extract-", tmpdir = raw_dir)
  dir.create(extraction_dir)
  extracted <- utils::unzip(archive, files = member, exdir = extraction_dir)
  extracted_file <- file.path(extraction_dir, member)
  if (length(extracted) != 1L || !file.exists(extracted_file)) {
    unlink(extraction_dir, recursive = TRUE)
    stop("Failed to extract ", dataset_file, " from ", archive)
  }
  if (!file.rename(extracted_file, dataset_path)) {
    unlink(extraction_dir, recursive = TRUE)
    stop("Could not preserve extracted raw data at ", dataset_path)
  }
  unlink(extraction_dir, recursive = TRUE)
} else {
  message("Preserving existing extracted source: ", dataset_path)
}

header <- readLines(dataset_path, n = 1L, warn = FALSE)
expected_header <- c(
  "Date", "Time", "Global_active_power", "Global_reactive_power", "Voltage",
  "Global_intensity", "Sub_metering_1", "Sub_metering_2", "Sub_metering_3"
)
if (!identical(strsplit(header, ";", fixed = TRUE)[[1L]], expected_header)) {
  stop("Extracted text file does not match the expected UCI dataset schema.")
}

metadata <- data.frame(
  source_url = source_url,
  download_date_utc = as.character(download_date),
  archive = basename(archive),
  archive_size_bytes = archive_info$size,
  archive_md5 = archive_md5,
  extracted_file = basename(dataset_path),
  extracted_size_bytes = file.info(dataset_path)$size,
  stringsAsFactors = FALSE
)
write.csv(metadata, file.path(raw_dir, "source_metadata.csv"), row.names = FALSE)
message("Verified UCI archive (", archive_info$size, " bytes, MD5 ", archive_md5, ").")
message("Raw dataset preserved at ", dataset_path)

