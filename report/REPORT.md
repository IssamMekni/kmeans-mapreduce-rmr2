# Distributed K-Means for Household Electricity Consumption

**Students:** Issam Mekni - Nidhal Saddouri<br>
**University / course:** ISLAIB<br>
**Academic year:** 2026/2027

## Contents

1. [Introduction](#1-introduction)
2. [Theoretical background](#2-theoretical-background)
3. [Development environment](#3-development-environment)
4. [Dataset description](#4-dataset-description)
5. [Data preprocessing](#5-data-preprocessing)
6. [Methodology and implementation](#6-methodology-and-implementation)
7. [Experimental results](#7-experimental-results)
8. [Performance comparison](#8-performance-comparison)
9. [Discussion](#9-discussion)
10. [Conclusion](#10-conclusion)
11. [References](#11-references)
12. [Appendix](#12-appendix)

> **Reproducibility status:** Raw data and detailed CSV artifacts are excluded
> from version control. The generated-result blocks below are populated only
> from measured pipeline outputs; before a run they explicitly report that no
> experiment results are recorded. Re-run `Rscript R/run_all.R` after changing
> the dataset or environment to refresh the result section and environment
> details.

## 1. Introduction

Data mining discovers structure and useful regularities in datasets.
Clustering is an unsupervised learning task that groups observations by
similarity without requiring class labels. This project examines household
electricity measurements with K-Means and compares an in-memory R
implementation to an iterative MapReduce implementation using `rmr2`.

K-Means is selected because its objective is explicit, its centroid updates
are easy to explain, and the sums and counts needed for those updates can be
aggregated by key. The experiment evaluates within-cluster sum of squares
(WCSS), convergence iterations, elapsed time, centroid agreement, and the
effect of increasing input size.

## 2. Theoretical background

Given observations \(x_i \in \mathbb{R}^d\), K-Means partitions them into
\(K\) clusters with centroids \(\mu_j\) by minimizing

\[
  \mathrm{WCSS} = \sum_{i=1}^{n} \lVert x_i - \mu_{c_i} \rVert_2^2,
\]

where \(c_i\) is the nearest-centroid assignment. Euclidean distance is
\(d(x_i,\mu_j)=\sqrt{\sum_{f=1}^{d}(x_{if}-\mu_{jf})^2}\). For fixed
assignments, a centroid is the arithmetic mean of the observations assigned
to its cluster. K-Means alternates assignment and centroid updates until
maximum centroid movement is no greater than the configured tolerance or
the iteration limit is reached.

The elbow method compares WCSS over candidate K values. WCSS cannot increase
when K increases, so the curve's diminishing returns—not a predetermined K—
inform a candidate choice. The implementation reports a geometric elbow
heuristic and retains the plotted curve for human review.

MapReduce distributes a map function over input records, groups intermediate
values by key during shuffle, and reduces each key's values. Here the mapper
assigns each standardized observation to a centroid and emits its cluster
key, a count of one, and feature sums. The reducer aggregates counts and
sums; the driver computes new centroids. A new MapReduce job is launched for
each iteration. A final MapReduce job emits observation assignments.

## 3. Development environment

The supplied Dockerfile pins R 4.3.3, Hadoop 3.3.6, and `rmr2` 3.3.1, and
installs `ggplot2`. The provided Hadoop configuration uses the local runner
and local filesystem. This setup executes actual Hadoop Streaming jobs, but
is not a multi-node distributed cluster.

`Rscript R/verify_environment.R` checks required packages and the Hadoop
Streaming JAR, then runs word-count and K-Means smoke tests. Actual host and
runtime details are recorded by the pipeline in generated results; do not
substitute assumed hardware specifications. For a cluster experiment, record
the node count, CPU, memory, Java, Hadoop configuration, and `rmr2` backend
used.

## 4. Dataset description

The Individual Household Electric Power Consumption dataset was collected
from a household in Sceaux, France, from December 2006 through November
2010. It contains one-minute measurements and nine original fields: Date,
Time, and seven electrical measurements. The original source reports
approximately 2.07 million rows. The raw archive is obtained from the UCI
Machine Learning Repository and retained without modification.

The seven clustering measurements are:

| Feature | Meaning |
|---|---|
| `Global_active_power` | Household global active power (kilowatts) |
| `Global_reactive_power` | Household global reactive power (kilowatts) |
| `Voltage` | Average voltage (volts) |
| `Global_intensity` | Household global current intensity (amperes) |
| `Sub_metering_1` | Active energy for kitchen appliances (watt-hours) |
| `Sub_metering_2` | Active energy for laundry appliances (watt-hours) |
| `Sub_metering_3` | Active energy for climate-control appliances (watt-hours) |

### Dataset profile and descriptive statistics

<!-- GENERATED DATA PROFILE START -->

Dataset overview:
| rows | columns | column_names | first_date | last_date |
| --- | --- | --- | --- | --- |
| 2075259 | 9 | Date, Time, Global_active_power, Global_reactive_power, Voltage, Global_intensity, Sub_metering_1, Sub_metering_2, Sub_metering_3 | 2006-12-16 | 2010-11-26 |

Column names, R data types, and missing-value counts:
| column | data_type | missing_values |
| --- | --- | --- |
| Date | character | 0 |
| Time | character | 0 |
| Global_active_power | numeric | 25979 |
| Global_reactive_power | numeric | 25979 |
| Voltage | numeric | 25979 |
| Global_intensity | numeric | 25979 |
| Sub_metering_1 | numeric | 25979 |
| Sub_metering_2 | numeric | 25979 |
| Sub_metering_3 | numeric | 25979 |

Seven-feature descriptive statistics (computed from all parsed raw records):
| feature | count | missing | minimum | maximum | mean | standard_deviation |
| --- | --- | --- | --- | --- | --- | --- |
| Global_active_power | 2049280 | 25979 | 0.076 | 11.122 | 1.09161503650062 | 1.05729416109398 |
| Global_reactive_power | 2049280 | 25979 | 0 | 1.39 | 0.123714476303873 | 0.112721979550716 |
| Voltage | 2049280 | 25979 | 223.2 | 254.15 | 240.839857974508 | 3.23998667900957 |
| Global_intensity | 2049280 | 25979 | 0.2 | 48.4 | 4.62775931058713 | 4.44439625978616 |
| Sub_metering_1 | 2049280 | 25979 | 0 | 88 | 1.12192330965022 | 6.15303108970127 |
| Sub_metering_2 | 2049280 | 25979 | 0 | 80 | 1.29851996798876 | 5.82202647317748 |
| Sub_metering_3 | 2049280 | 25979 | 0 | 31 | 6.45844735712055 | 8.43715390866549 |

<!-- GENERATED DATA PROFILE END -->

### Dataset exploration

The following plots are generated from the downloaded raw data. Histogram
and boxplot panels use a seeded sample when the complete dataset is too
large for practical plotting; the profile and summary statistics use all
rows.

![Missing values by feature](../plots/dataset/missing_values.png)

![Raw feature histograms](../plots/dataset/feature_histograms.png)

![Feature correlation heatmap](../plots/dataset/correlation_heatmap.png)

![Raw feature boxplots](../plots/dataset/feature_boxplots.png)

The dataset includes missing values and skewed, outlier-prone consumption
measurements. These characteristics can affect Euclidean-distance clustering
and are retained as limitations rather than hidden by an unreported
transformation.

## 5. Data preprocessing

The source is parsed using semicolon delimiters and `?` as the missing-value
marker. Date and Time are retained in the cleaned source for traceability but
are excluded from the feature matrix. Rows with any missing or non-finite
selected feature are removed. The number of input rows, removed rows, and
retained rows is stored in `data/processed/preprocessing_summary.csv`.

Each selected feature is standardized using the cleaned dataset's mean and
sample standard deviation:

\[
  z_{if} = \frac{x_{if}-\bar{x}_f}{s_f}.
\]

The saved `scaling_parameters.csv` makes this transform reproducible. The
same standardized rows are supplied to both algorithms. No PCA, feature
engineering, or additional clustering method is used. Standardization
equalizes feature scales but does not make highly skewed distributions
normal or remove the influence of outliers.

![Standardized feature distributions](../plots/dataset/standardized_boxplots.png)

## 6. Methodology and implementation

### Classical K-Means

The baseline uses an explicit Lloyd iteration in R. Initial centroids are
selected as distinct observations with a fixed seed and saved to CSV. The
same centroid matrix is passed to the MapReduce implementation. Assignment
ties are resolved by the first centroid. Empty clusters are reseeded to
distinct observations with greatest current distance from their nearest
centroid. WCSS is calculated independently from final labels and centroids.

### MapReduce K-Means

The Hadoop implementation uses `rmr2::to.dfs()` and `rmr2::mapreduce()`:

1. **Map:** assign every feature vector in a mapper batch to its nearest
   centroid, then emit one cluster identifier and one count plus seven
   feature sums per represented cluster in that batch.
2. **Shuffle:** Hadoop groups partial sufficient statistics by cluster;
   record identifiers and individual measurements are not shuffled onward.
3. **Reduce:** sum counts and feature sums per cluster across mapper batches.
4. **Driver:** divide sums by counts, handle empty clusters consistently,
   check maximum centroid movement, and launch the next MapReduce job unless
   converged or at the iteration limit.
5. **Final assignment:** run a final MapReduce pass and validate that every
   input record has exactly one valid cluster label.

The reducer receives sufficient statistics rather than carrying record IDs
or unrelated input fields through the iterative centroid calculation. The
benchmark records the configured backend. Hadoop local mode is reported as
local execution and must not be described as a distributed speedup.

### Experimental configuration

The default seed is 42, tolerance is \(10^{-6}\), maximum iterations are
100, and elbow values are K=1 through K=10. Default benchmark sizes are
1,000, 10,000, 100,000, 500,000, 1,000,000, and the full cleaned dataset,
subject to available data and resources. Each size is a deterministic sample
without replacement (except the full dataset); both methods use the exact
same selected records and initial centers. Classical timings are repeated
and averaged; MapReduce is timed as a complete run including input staging
and job overhead.

## 7. Experimental results

**This section is populated only from the generated experiment files.** Run
the documented pipeline and review the recorded status before interpreting
results. The selected K is an elbow heuristic that should be justified from
the curve, not accepted automatically.

<!-- GENERATED RESULTS START -->

### Environment recorded by the run
| item | value |
| --- | --- |
| Operating system | Linux 6.8.0-1070-azure x86_64 |
| R version | 4.3.3 |
| Java version | openjdk version "11.0.33.1" 2026-11-17 |
| Hadoop version | Hadoop 3.3.6 |
| Hadoop Streaming JAR | /opt/hadoop/share/hadoop/tools/lib/hadoop-streaming-3.3.6.jar |
| Available physical CPU cores | 2 |
| Reported physical memory | 8131856 kB |
| ggplot2 version | 4.0.4 |
| rmr2 version | 3.3.1 |
| Configured MapReduce backend | hadoop |

### Preprocessing counts
| rows_before_cleaning | rows_after_cleaning | rows_removed | feature_count | missing_value_strategy |
| --- | --- | --- | --- | --- |
| 2075259 | 2049280 | 25979 | 7 | Remove rows with any missing or non-finite selected feature |

### Dataset source and run configuration
| source_url | download_date_utc | archive | archive_size_bytes | archive_md5 | extracted_file | extracted_size_bytes |
| --- | --- | --- | --- | --- | --- | --- |
| https://archive.ics.uci.edu/static/public/235/individual+household+electric+power+consumption.zip | 2026-11-28 | individual-household-electric-power-consumption.zip | 20640916 | 41f51806846b6b567b8ae701a300a3de | household_power_consumption.txt | 132960755 |
| seed | selected_k | tolerance | max_iterations | dataset_rows | elbow_dataset_rows | elbow_max_k | dataset_version_md5 | r_version | rmr2_version | ggplot2_version | backend | requested_sizes | repetitions | generated_utc |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 42 | 2 | 1e-06 | 100 | 2049280 | 1000 | 3 | 41f51806846b6b567b8ae701a300a3de | 4.3.3 | 3.3.1 | 4.0.4 | hadoop | full | 1 | 2026-12-10 12:33:32 UTC |

This recorded run evaluated K=1 through K=3 using 1000 observations for elbow analysis. The benchmark matrix requested: full.

The normalized endpoint-line heuristic selected **K = 2**. Review the elbow curve before treating this as a substantive modeling choice.

### Elbow measurements
| k | method | dataset_rows | iterations | elapsed_seconds | wcss | backend | status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | classical | 1000 | 2 | 0.105 | 6877.2037911106 | in-memory R | success |
| 1 | mapreduce | 1000 | 2 | 60.944 | 6877.2037911106 | rmr2/hadoop | success |
| 2 | classical | 1000 | 3 | 0.007000000000005 | 4707.12272145616 | in-memory R | success |
| 2 | mapreduce | 1000 | 3 | 76.992 | 4707.12272145616 | rmr2/hadoop | success |
| 3 | classical | 1000 | 9 | 0.0029999999999859 | 3523.93976536145 | in-memory R | success |
| 3 | mapreduce | 1000 | 9 | 194.258 | 3523.93976536145 | rmr2/hadoop | success |

### Largest successful classical run: 2049280 observations
Centroids are expressed in standardized feature units.
| cluster | Global_active_power | Global_reactive_power | Voltage | Global_intensity | Sub_metering_1 | Sub_metering_2 | Sub_metering_3 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 0.971776698302315 | 0.16478445372573 | -0.453566943053301 | 0.959803283160548 | 0.283771297239321 | 0.251525004448148 | 1.12387948241284 |
| 2 | -0.604316450418982 | -0.102474113995253 | 0.282058589727687 | -0.596870571390902 | -0.176468177697661 | -0.156415252748155 | -0.698904244871246 |

Cluster membership counts:
| cluster | observations |
| --- | --- |
| 1 | 785749 |
| 2 | 1263531 |

Descriptive centroid reading (standardized feature coordinates):
Cluster 1 (785749 observations) has its highest standardized centroid on `Sub_metering_3` (1.12) and lowest on `Voltage` (-0.454).
Cluster 2 (1263531 observations) has its highest standardized centroid on `Voltage` (0.282) and lowest on `Sub_metering_3` (-0.699).

<!-- GENERATED RESULTS END -->

### Elbow curve

![WCSS by K](../plots/elbow/elbow_plot.png)

### Final clustering

![Cluster sizes](../plots/clusters/cluster_sizes.png)

![Standardized centroids](../plots/clusters/centroid_comparison.png)

![Two-feature cluster view](../plots/clusters/clusters_2d.png)

The two-dimensional view shows only Global active power and Voltage from the
seven-dimensional clustering. It is not a projection of the complete
seven-dimensional feature space. Interpret clusters only from the saved
centroid values; do not infer household behavior unsupported by those
measurements.

## 8. Performance comparison

The complete table is generated from `results/household_power/comparison.csv`. It records
dataset size, K, iteration count, mean elapsed time and variability when
available, WCSS, backend, and success/failure status. Failed or unavailable
experiments remain explicit in the results; they are not replaced with
fabricated values or hidden smaller samples.

<!-- GENERATED PERFORMANCE START -->

The measured benchmark rows cover dataset size(s): 2049280. This is the executed matrix, not an assertion that all default sizes completed.

| dataset | method | rows | clusters | iterations | elapsed_seconds | elapsed_sd_seconds | wcss | centroid_rmse | wcss_difference | backend | status | converged | error |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 2049280 | classical | 2049280 | 2 | 9 | 3.055 | 0 | 9877808.13849193 | 1.4130832128154e-15 | 0 | in-memory R | success | TRUE | not available |
| 2049280 | mapreduce | 2049280 | 2 | 9 | 485.978 | 0 | 9877808.13849193 | 1.4130832128154e-15 | 0 | rmr2/hadoop | success | TRUE | not available |

A backend value of `rmr2/hadoop` identifies Hadoop Streaming; this project container uses Hadoop local mode unless separately configured for a cluster.

<!-- GENERATED PERFORMANCE END -->

![Execution time versus dataset size](../plots/performance/execution_time.png)

![Iterations versus dataset size](../plots/performance/iterations.png)

![WCSS comparison](../plots/performance/wcss_comparison.png)

![Classical and MapReduce execution-time comparison](../plots/performance/classical_vs_mapreduce.png)

Interpret timing carefully. Hadoop job launch, serialization, input staging,
and data transfer can dominate on small inputs. Results from the provided
single-container local runner measure those costs and cannot establish
multi-node scalability. A performance claim requires successful,
configuration-matched measurements on a documented cluster.

## 9. Discussion

K-Means is sensitive to initialization, outliers, and the choice of K. Z-score
standardization puts the seven numeric fields on a comparable scale, but
heavy tails and extreme measurements still affect means and squared
distances. The selected K is therefore a modeling decision, supported by the
elbow curve and centroid descriptions rather than an assumed universal
answer.

MapReduce makes cluster sufficient-statistic aggregation parallelizable, but
K-Means requires a sequence of jobs with a synchronization point after every
centroid update. The number of iterations and job overhead are central to
performance. A local Hadoop backend validates the MapReduce implementation;
it does not demonstrate cluster-level parallel speedup. Additional
limitations include the selected missing-data policy and any resource-based
omissions in the requested benchmark sizes.

## 10. Conclusion

This project provides a reproducible R and `rmr2` workflow for cleaning the
UCI household power data, standardizing seven measurements, running
classical and iterative MapReduce K-Means, and comparing their quality and
runtime. Conclusions about the selected K, cluster characteristics, or
performance must be written from the generated successful results. The
pipeline deliberately records unavailable and failed runs rather than
claiming unsupported outcomes.

## 11. References

1. Dua, D. and Graff, C. (2019). *UCI Machine Learning Repository:
   Individual Household Electric Power Consumption*.
   <https://doi.org/10.24432/C58K54>.
2. MacQueen, J. (1967). Some methods for classification and analysis of
   multivariate observations. *Proceedings of the Fifth Berkeley Symposium
   on Mathematical Statistics and Probability*, 1, 281–297.
3. Lloyd, S. (1982). Least squares quantization in PCM. *IEEE Transactions
   on Information Theory*, 28(2), 129–137.
4. Dean, J. and Ghemawat, S. (2004). MapReduce: Simplified data processing
   on large clusters. *OSDI*, 137–150.
5. R Core Team. *R: A language and environment for statistical computing*.
   <https://www.r-project.org/>.
6. Revolution Analytics. *rmr2: R and Hadoop Streaming*.
   <https://github.com/RevolutionAnalytics/RHadoop/wiki>.
7. Apache Software Foundation. *Apache Hadoop Streaming*.
   <https://hadoop.apache.org/docs/stable/hadoop-streaming/HadoopStreaming.html>.

## 12. Appendix

### Project structure

```text
R/
  common.R
  download_data.R
  inspect_data.R
  prepare_data.R
  kmeans_classic.R
  kmeans_mapreduce.R
  calculate_wcss.R
  elbow_analysis.R
  run_benchmarks.R
  plot_results.R
  run_all.R
data/raw/        Downloaded UCI archive and extracted source (not committed)
data/processed/  Cleaned/standardized data and profiles (not committed)
plots/           Generated PNG figures
results/         Generated measurements and intermediate tables
report/REPORT.md
```

### Reproduction

```sh
docker build -t household-power-kmeans .
docker run --rm -it -v "$PWD:/workspace" -w /workspace household-power-kmeans
Rscript R/verify_environment.R
Rscript R/run_all.R
```

The scripts can also be run independently; see the root README for exact
arguments and supported environment variables. Raw data and generated
results are excluded from version control.
