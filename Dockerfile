# Circle_finder BAM 流程运行环境：与 Galaxy 工具 circle_finder_bam.xml 中声明的版本一致。
# 仅安装 circle_finder_bam_pipeline.sh 所需二进制（samtools、bedtools、samblaster）；脚本挂载/拷贝由 K8s/Galaxy 另行配置。
#
# 基础镜像：Galaxy 用 bulk RNA / Quarto 基础层（R 4.4.1、Quarto 1.6.40、TeX Live 2025），与本仓库 base-image-Bioconductor 描述一致。
#
# 构建示例：
#   cd /home/ubuntu/zhaoyiran/TOOL-Dockerfile/circle_finder
#   docker build -t quay.io/1733295510/circle-finder:V1.0.0 .

FROM quay.io/1733295510/bulkrna_base_bioconductor:V1

LABEL maintainer="1733295510 <1733295510@qq.com>"
LABEL org.opencontainers.image.title="Circle_finder BAM runtime"
LABEL org.opencontainers.image.description="samtools 1.17, bedtools 2.31.x, samblaster 0.1.26 for Circle_finder BAM pipeline."

ENV DEBIAN_FRONTEND=noninteractive

ARG SAMTOOLS_VERSION=1.17
ARG BEDTOOLS_VERSION=2.31.1
# GregoryFaust/samblaster 发布标签为 v.0.1.26
ARG SAMBLASTER_TAG=v.0.1.26

USER root

# 解压与 make 仅在 docker build 时发生；目录可任选可写临时路径（常见写法为 /tmp，亦可 /usr/src/build 等）。
# 最终二进制由 --prefix=/usr/local 与 PREFIX=/usr/local 安装，与「当前工作目录」无关，也不对应宿主机 /home/ubuntu/...。
# 三个包分多条 RUN：单步耗时更短、失败重试时可复用已完成层（避免一步超时整段重做）。
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        build-essential \
        wget \
        ca-certificates \
        zlib1g-dev \
        libbz2-dev \
        liblzma-dev \
        libcurl4-openssl-dev \
        libssl-dev

RUN set -eux; \
    cd /tmp; \
    wget -q "https://github.com/samtools/samtools/releases/download/${SAMTOOLS_VERSION}/samtools-${SAMTOOLS_VERSION}.tar.bz2"; \
    tar -xjf "samtools-${SAMTOOLS_VERSION}.tar.bz2"; \
    cd "samtools-${SAMTOOLS_VERSION}"; \
    ./configure --prefix=/usr/local --without-curses; \
    make -j"$(nproc)"; \
    make install; \
    cd /tmp; \
    rm -rf "samtools-${SAMTOOLS_VERSION}" "samtools-${SAMTOOLS_VERSION}.tar.bz2"

RUN set -eux; \
    cd /tmp; \
    wget -q "https://github.com/arq5x/bedtools2/releases/download/v${BEDTOOLS_VERSION}/bedtools-${BEDTOOLS_VERSION}.tar.gz"; \
    tar -xzf "bedtools-${BEDTOOLS_VERSION}.tar.gz"; \
    cd bedtools2; \
    make -j"$(nproc)"; \
    make install PREFIX=/usr/local; \
    cd /tmp; \
    rm -rf bedtools2 "bedtools-${BEDTOOLS_VERSION}.tar.gz"

# GitHub 源码包顶层目录为 samblaster-<标签全名>，如 samblaster-v.0.1.26（勿用 sed 成 0.1.26）
RUN set -eux; \
    cd /tmp; \
    wget -q "https://github.com/GregoryFaust/samblaster/archive/refs/tags/${SAMBLASTER_TAG}.tar.gz" -O samblaster-src.tar.gz; \
    tar -xzf samblaster-src.tar.gz; \
    cd "samblaster-${SAMBLASTER_TAG}"; \
    make -j"$(nproc)"; \
    install -m755 samblaster /usr/local/bin/; \
    cd /tmp; \
    rm -rf samblaster-src.tar.gz samblaster-*

RUN set -eux; \
    apt-get purge -y --auto-remove \
        build-essential \
        wget \
        zlib1g-dev \
        libbz2-dev \
        liblzma-dev \
        libcurl4-openssl-dev \
        libssl-dev; \
    rm -rf /var/lib/apt/lists/*

# 与 Galaxy job 常见工作一致；脚本内 samtools/bedtools/samblaster 已在 PATH（不依赖 conda 前缀）
WORKDIR /work

RUN set -eux; \
    samtools --version | head -1; \
    bedtools --version; \
    test -x /usr/local/bin/samblaster
