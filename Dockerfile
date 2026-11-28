FROM rocker/r-ver:4.3.3

ARG HADOOP_VERSION=3.3.6
ENV JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64 \
    HADOOP_VERSION=${HADOOP_VERSION} \
    HADOOP_HOME=/opt/hadoop \
    HADOOP_CMD=/opt/hadoop/bin/hadoop \
    HADOOP_STREAMING=/opt/hadoop/share/hadoop/tools/lib/hadoop-streaming-${HADOOP_VERSION}.jar \
    PATH=/opt/hadoop/bin:/opt/hadoop/sbin:${PATH}

RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates \
      curl \
      openjdk-11-jdk-headless \
      libcurl4-openssl-dev \
      libssl-dev \
      libxml2-dev \
      make \
      g++ \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL "https://archive.apache.org/dist/hadoop/common/hadoop-${HADOOP_VERSION}/hadoop-${HADOOP_VERSION}.tar.gz" \
      -o /tmp/hadoop.tar.gz \
    && tar -xzf /tmp/hadoop.tar.gz -C /opt \
    && ln -s "/opt/hadoop-${HADOOP_VERSION}" "${HADOOP_HOME}" \
    && rm /tmp/hadoop.tar.gz

RUN mkdir -p "/opt/hadoop-${HADOOP_VERSION}/etc/hadoop" /workspace \
    && printf '%s\n' \
      '<configuration>' \
      '  <property><name>fs.defaultFS</name><value>file:///</value></property>' \
      '</configuration>' \
      > "/opt/hadoop-${HADOOP_VERSION}/etc/hadoop/core-site.xml" \
    && printf '%s\n' \
      '<configuration>' \
      '  <property><name>mapreduce.framework.name</name><value>local</value></property>' \
      '</configuration>' \
      > "/opt/hadoop-${HADOOP_VERSION}/etc/hadoop/mapred-site.xml"

RUN Rscript -e 'install.packages(c("Rcpp", "RJSONIO", "digest", "functional", "stringr", "plyr", "caTools", "ggplot2"), repos="https://cloud.r-project.org")' \
    && Rscript -e 'install.packages("https://cran.r-project.org/src/contrib/Archive/reshape2/reshape2_1.4.4.tar.gz", repos=NULL, type="source")' \
    && Rscript -e 'install.packages("https://github.com/RevolutionAnalytics/rmr2/releases/download/3.3.1/rmr2_3.3.1.tar.gz", repos=NULL, type="source")'

ENV HADOOP_CONF_DIR=/opt/hadoop/etc/hadoop
WORKDIR /workspace
CMD ["bash"]

