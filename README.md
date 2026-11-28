# Household Power K-Means with R and `rmr2`

This project compares classical K-Means with an iterative MapReduce K-Means
implementation using **R, `rmr2`, and Hadoop Streaming** on the UCI Individual
Household Electric Power Consumption dataset. Both methods use the same seven
standardized numerical features, seeded initial centroids, convergence
tolerance, and maximum iteration count.

The MapReduce implementation launches a Hadoop MapReduce job for each
centroid-update iteration. The supplied container configures Hadoop's local
runner: this verifies the MapReduce workflow but is **not a multi-node
distributed performance test**.

## Requirements and environment

The provided Docker image pins R 4.3.3 and Hadoop 3.3.6 and installs `rmr2`
3.3.1 plus `ggplot2`. Docker is required on a host that does not already have
the configured R/Hadoop environment.

Build and enter the environment from the repository root:

```sh
docker build -t household-power-kmeans .
docker run --rm -it -v "$PWD:/workspace" -w /workspace household-power-kmeans
```

Inside the container, check dependencies and run a real MapReduce word-count
and K-Means smoke test:

```sh
Rscript R/verify_environment.R
```

## Dataset and preprocessing

Download and verify the official UCI archive from the
[UCI dataset page](https://archive.ics.uci.edu/dataset/235/individual+household+electric+power+consumption).
The downloaded ZIP is retained in `data/raw/`; the extracted text file is not
modified. Archive size, MD5, source URL, extraction name, and download date are recorded in
`data/raw/source_metadata.csv`.

```sh
Rscript R/download_data.R
Rscript R/inspect_data.R
Rscript R/prepare_data.R
```

Preprocessing converts `?` to missing values, removes rows that have missing
or non-finite values in any of the seven measurement fields, and records the
removed row count. The cleaned source columns, the standardized clustering
matrix, scaling parameters, preprocessing summary, dataset profile, and
descriptive statistics are written under `data/processed/`. Standardization
uses the cleaned dataset's feature means and sample standard deviations.
`record_id` preserves each retained observation's original row number.

Feature skew and extreme values are not transformed; standardization does not
remove outlier influence. The generated histogram and boxplot files make
these limitations visible.

## Run individual stages

Create the K-versus-WCSS elbow results on a seeded sample (10,000 rows by
default), then compare K=1 through K=10 with both algorithms:

```sh
Rscript R/elbow_analysis.R data/processed/standardized.csv results/household_power/elbow 10000 10 42
```

Review `results/household_power/elbow/elbow_results.csv`,
`results/household_power/elbow/selected_k.csv`, and
`plots/elbow/elbow_plot.png`. The suggested K is the maximum perpendicular
distance from the normalized endpoint line; it is a heuristic and must be
reviewed against the plotted curve and project interpretation. K is not
assumed in advance.

Run the classical implementation alone:

```sh
Rscript R/kmeans_classic.R data/processed/standardized.csv results/household_power/classical 5 42
```

Run MapReduce K-Means alone (requires the configured Hadoop environment):

```sh
Rscript R/kmeans_mapreduce.R data/processed/standardized.csv results/household_power/mapreduce 5 42
```

Run matched benchmarks. The defaults request 1,000, 10,000, 100,000, 500,000,
1,000,000, and all cleaned observations; each smaller dataset is a seeded
sample without replacement from the standardized dataset. Both methods use
identical rows and initial centers. Requests larger than the cleaned dataset
are recorded as unavailable, not silently replaced by smaller samples.

```sh
Rscript R/run_benchmarks.R data/processed/standardized.csv results/household_power 5 42 "1000,10000,100000,500000,1000000,full" 3
Rscript R/plot_results.R results/household_power/comparison.csv plots data/processed/standardized.csv results/household_power/elbow/elbow_results.csv
```

Each method writes assignments, initial/final centroids, centroid history,
metrics, and status under `results/household_power/rows_<size>/`. The aggregate benchmark
table includes time, standard deviation where repetitions are used, WCSS,
iteration count, centroid RMSE between methods, absolute WCSS difference,
backend, and status. Classical timing averages the requested number of runs;
MapReduce timing is one full run and includes Hadoop input
staging and job overhead. Missing and failed runs are explicitly reported in
`failed_runs.csv` and `elbow_failures.csv`.

The WCSS utility independently verifies a saved run:

```sh
Rscript R/calculate_wcss.R data/processed/standardized.csv results/household_power/rows_1000/classical_assignments.csv results/household_power/rows_1000/classical_centroids.csv
```

## Reproduce the full workflow

The single entry point downloads, profiles, prepares, performs elbow analysis,
benchmarks, creates plots, and refreshes the report:

```sh
Rscript R/run_all.R
```

The default full run can be resource-intensive because each MapReduce
iteration starts a Hadoop job. Tune the run while preserving explicit
provenance with environment variables:

```sh
ELBOW_ROWS=10000 ELBOW_MAX_K=10 BENCHMARK_SIZES="1000,10000,full" BENCHMARK_REPETITIONS=3 Rscript R/run_all.R
```

Set `RMR2_BACKEND=hadoop` for Hadoop Streaming. The optional `local` backend
is a local `rmr2` backend and must not be described as Hadoop or distributed
execution. Record the chosen backend when comparing runs.

## Output layout

- `data/raw/`: preserved UCI ZIP and extracted source; ignored by Git.
- `data/processed/`: cleaned and standardized data plus provenance; ignored.
- `results/household_power/`: benchmark, elbow, centroids, assignments, and metrics; ignored.
- `plots/`: generated dataset, elbow, cluster, and performance PNG files.
- `report/REPORT.md`: academic report with generated-result placeholders
  populated by the full pipeline.

Raw data and generated experiment artifacts are intentionally not committed.
Use `Rscript R/run_all.R` to regenerate outputs. Cite the UCI dataset and
describe local-mode versus multi-node execution accurately; local-mode timing
cannot support a claim of distributed scalability or speedup.
