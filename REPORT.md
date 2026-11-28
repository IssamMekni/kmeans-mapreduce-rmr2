# K-means Clustering with R, `rmr2`, and Hadoop

## Abstract

This project implements and compares classical K-means clustering in R with
an iterative MapReduce implementation using the `rmr2` package and Hadoop
Streaming. The Mall Customers dataset was cleaned and standardized, and
benchmark inputs of 200 and 1,000 rows were run through both implementations.
In both experiments, the implementations returned identical cluster
assignments (adjusted Rand index 1.0) and identical within-cluster sum of
squares (WCSS). The Hadoop timings were much longer in the tested
single-container local-mode environment. These results verify functional
agreement and the workflow; they do not demonstrate distributed scalability.

## 1. Project objectives

- Verify a compatible R, Hadoop, and `rmr2` environment before implementing
  the analysis.
- Prepare normalized numeric features from the Mall Customers dataset.
- Implement classical and Hadoop MapReduce K-means with the same inputs and
  initial centers.
- Record cluster assignments, centroids, iteration counts, elapsed time,
  WCSS, and agreement between clusterings.
- Generate comparison charts from measured results without inventing
  performance data.

## 2. Environment and verification

The project container uses:

| Component | Version |
|---|---:|
| R | 4.3.3 |
| Apache Hadoop | 3.3.6 |
| `rmr2` | 3.3.1 |
| Java | OpenJDK 11 |

`rmr2` is installed from its GitHub release because it is not distributed on
CRAN. The container configures Hadoop's local filesystem and local MapReduce
runner, allowing Hadoop Streaming jobs to run without a separate HDFS
service.

The environment verification script loads the required packages, checks the
Hadoop command and Streaming JAR, and runs an actual `rmr2::mapreduce` word
count. The smoke test passed in this environment.

## 3. Dataset and preparation

The input is the 200-row Mall Customers CSV sourced from
[abcom-mltutorials/mall](https://github.com/abcom-mltutorials/mall). Customer
ID and gender are excluded from the distance calculation. The three numeric
features are age, annual income, and spending score. Incomplete and
non-finite rows are removed, then each feature is standardized using its
mean and sample standard deviation:

| Feature | Mean | Standard deviation |
|---|---:|---:|
| Age | 38.85 | 13.9690 |
| Annual income (k$) | 60.56 | 26.2647 |
| Spending score (1–100) | 50.20 | 25.8235 |

The 200-row input uses the source rows in a seeded randomized order. The
1,000-row input is a seeded bootstrap sample with replacement from those
same 200 customers. Thus, the larger input is useful for testing how input
size affects this workflow, but it does not represent 1,000 independently
observed customers.

## 4. Implementations

### Classical K-means

The baseline uses R's `stats::kmeans()` with the Lloyd algorithm and a maximum
of 100 iterations. It uses five initial centers selected with seed 42. The
reported classical elapsed time is the average of ten runs on the same input
and starting centers.

### MapReduce K-means

The distributed implementation uses `rmr2::to.dfs()` and
`rmr2::mapreduce()` with Hadoop Streaming:

1. Each row, including its record ID, is staged as a Hadoop input record.
2. The mapper calculates squared Euclidean distances to the current centers
   and emits each point under its nearest cluster key.
3. The reducer computes a mean feature vector for each cluster.
4. The driver updates centers, reseeds empty clusters to farthest points, and
   repeats until center movement is at most `1e-6` or the 100-iteration
   limit is reached.
5. A final Hadoop MapReduce job emits a cluster assignment for each record.

The MapReduce elapsed time includes Hadoop input staging, iterative job
execution, and final assignment collection. It is not directly comparable to
the in-memory baseline as a measure of algorithm-only compute time.

## 5. Benchmark method

Both methods were run on the same normalized CSV for each dataset, with
`k = 5` and the same seeded initial centers. The recorded WCSS is the sum of
squared distances from each point to its assigned centroid. The adjusted
Rand index (ARI) compares the two assignment labelings while accounting for
arbitrary cluster-number permutations; it measures agreement between these
implementations, not accuracy against known ground-truth labels.

All numbers below were measured in the project container. Classical timings
are the mean of ten runs; MapReduce timings are the elapsed time for one
complete MapReduce run.

| Rows | Method | Iterations | Elapsed seconds | WCSS | ARI vs. other method |
|---:|---|---:|---:|---:|---:|
| 200 | Classical R | 8 | 0.0002 | 167.9796 | 1.0 |
| 200 | `rmr2` + Hadoop | 8 | 114.405 | 167.9796 | 1.0 |
| 1,000 | Classical R | 6 | 0.0004 | 827.1489 | 1.0 |
| 1,000 | `rmr2` + Hadoop | 6 | 85.973 | 827.1489 | 1.0 |

The outputs show that both implementations converged to identical
assignments and WCSS for these tested inputs. The measured Hadoop elapsed
times were about 114.405 seconds for 200 rows and 85.973 seconds for 1,000
rows. The lower time in the second run is an observed measurement, not
evidence that larger inputs generally run faster; local execution times can
vary with JVM startup, Hadoop task overhead, and container load.

## 6. Interpretation and limitations

The experiments verify that the `rmr2` MapReduce pipeline executes real
Hadoop Streaming jobs and reproduces the classical K-means result for the
tested cases. They also show that MapReduce setup and serialization overhead
dominate computation at these small input sizes.

This environment uses Hadoop's single-container local runner, not a
multi-node cluster. As a result:

- The measured times are not distributed-cluster performance measurements.
- The two dataset sizes are too small and too few to establish scalability.
- The 1,000-row input is bootstrapped from the original dataset and is not
  additional observed customer data.
- ARI describes agreement between methods and does not establish that either
  clustering is objectively correct.
- Results depend on the input sample, initialization seed, and runtime
  environment.

Scalability claims require repeated benchmarks on a configured multi-node
Hadoop cluster, with hardware and cluster settings documented. Larger input
sizes should be generated or sourced with their provenance clearly stated.

## 7. Reproduction

From the project root, in the provided container:

```sh
Rscript R/verify_environment.R
Rscript R/download_data.R
Rscript R/prepare_data.R data/raw/Mall_Customers.csv data/processed 200,1000
Rscript R/run_benchmarks.R data/processed results 5 42
Rscript R/plot_results.R results/comparison.csv results
```

The scripts write per-method assignment, centroid, and metric CSV files under
`results/mall_<size>/`, an aggregate `results/comparison.csv`, and PNG charts.
The benchmark table and charts produced for this report are:

- [Measured comparison table](results/comparison.csv)
- [Execution-time chart](results/execution_time.png)
- [WCSS chart](results/wcss.png)

## 8. Conclusion

The project delivers a reproducible classical-versus-MapReduce K-means
workflow using R, the actual `rmr2` package, and Hadoop Streaming. The
environment smoke test and 200- and 1,000-row comparisons passed. On these
small workloads the classical R implementation was substantially faster,
while both methods returned matching cluster assignments and WCSS. Because
the Hadoop jobs ran in single-container local mode, distributed scalability
remains to be evaluated on a multi-node cluster.
