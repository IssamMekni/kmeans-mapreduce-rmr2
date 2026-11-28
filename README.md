# K-means with R and Hadoop MapReduce

This project compares classical R `kmeans()` with an iterative K-means
implementation whose assignment and centroid-update steps run through
`rmr2` and Hadoop Streaming. The Codespaces container uses Hadoop's local
MapReduce runner for a reproducible smoke test; use a configured Hadoop
cluster for distributed scalability measurements.

## Environment

The container pins R 4.3.3, Apache Hadoop 3.3.6, and `rmr2` 3.3.1. The
`rmr2` package is distributed as a GitHub release rather than through CRAN.
The container configures Hadoop local mode and the local filesystem, which
lets the Hadoop Streaming job run without a separate HDFS daemon.

Open this repository in GitHub Codespaces, or build locally:

```sh
docker build -t rmr2-kmeans .
docker run --rm -it -v "$PWD:/workspace" -w /workspace rmr2-kmeans
```

Verify the environment before proceeding:

```sh
Rscript R/verify_environment.R
```

The check confirms R, Hadoop, and `rmr2`, then runs an actual `rmr2::mapreduce`
word-count job on Hadoop. A successful package load by itself is not treated
as verification.

## Data and normalization

Download the Mall Customers CSV and prepare normalized numeric features:

```sh
Rscript R/download_data.R
Rscript R/prepare_data.R data/raw/Mall_Customers.csv data/processed 200,1000,5000
```

The download script obtains the 200-row public dataset from
[abcom-mltutorials/mall](https://github.com/abcom-mltutorials/mall). The
preparation step validates its expected schema, excludes the non-numeric
customer ID and gender columns, standardizes Age, Annual Income, and Spending
Score, and writes deterministic benchmark inputs at the requested row counts.
Larger files are bootstrap samples (sampling with replacement) of the original
customers; they are for measuring input-size effects, not additional observed
customers. Scaling parameters are saved in `data/processed/scaling.csv`.

## Run and compare

```sh
Rscript R/run_benchmarks.R data/processed results 5 42
Rscript R/plot_results.R results/comparison.csv results
```

The arguments to `run_benchmarks.R` are input directory, results directory,
cluster count, and seed. Both algorithms use the same normalized input and
the same initial centers for each dataset. Results include row-level cluster
assignments, centroids, WCSS, iteration count, and elapsed seconds for each
method. Classical timing is averaged across 10 runs to improve resolution for
small inputs; MapReduce timing includes local input staging and Hadoop job
overhead. The comparison table also includes the adjusted Rand index between
the two assignment sets as a label-independent measure of clustering
agreement (not ground-truth accuracy). The plot script writes execution-time
and WCSS charts.

`rmr2` receives every input row as a Hadoop record. Each iteration assigns
points in the mapper and calculates cluster means in the reducer. Empty
clusters are reseeded to the currently farthest point. The final assignments
are also collected with a Hadoop MapReduce pass.

Benchmark figures are generated from live runs. The repository does not
include fabricated timing or quality results. A single-container local-mode
run measures Hadoop/serialization overhead, not cluster speedup. For
meaningful scalability claims, deploy the same scripts to an appropriately
configured multi-node Hadoop cluster and document its hardware and settings.

## Reproducibility

The preparation and benchmark scripts accept explicit seeds. Generated data
and benchmark results are excluded from version control by default. Keep the
raw source CSV and produced results alongside any report when you need to
preserve a particular experimental run.

