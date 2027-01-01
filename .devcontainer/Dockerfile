FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    pkg-config \
    clang-19 \
    lld-19 \
    libc6-dev \
    libavformat-dev \
    libavcodec-dev \
    libavutil-dev \
    libswresample-dev \
    libpulse-dev \
    libpipewire-0.3-dev \
    libwayland-dev \
    libxkbcommon-dev \
    libxcb1-dev \
    libxcb-randr0-dev \
    libfreetype-dev \
    libharfbuzz-dev \
    libfontconfig-dev \
    libdbus-1-dev \
    libgnutls28-dev \
    mesa-vulkan-drivers \
    libvulkan1 \
    unzip \
    dpkg-dev \
    make \
    nasm \
    patchelf \
    python3 \
    python3-pip \
    python3-gi \
    gir1.2-javascriptcoregtk-4.1 \
    time \
    xz-utils \
    && ln -sf /usr/bin/clang-19 /usr/local/bin/clang \
    && ln -sf /usr/bin/clang++-19 /usr/local/bin/clang++ \
    && ln -sf /usr/bin/lld-19 /usr/local/bin/lld \
    && mkdir -p /tmp/wgpu \
    && case "$(uname -m)" in \
        x86_64) wgpu_sha=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a ;; \
        aarch64) wgpu_sha=015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a ;; \
        *) echo "no pinned wgpu-native for $(uname -m)" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-$(uname -m)-release.zip" -o /tmp/wgpu/wgpu.zip \
    && echo "$wgpu_sha  /tmp/wgpu/wgpu.zip" | sha256sum -c - \
    && unzip -q /tmp/wgpu/wgpu.zip -d /tmp/wgpu \
    && mkdir -p /usr/local/include/webgpu /usr/local/lib \
    && cp /tmp/wgpu/include/webgpu/*.h /usr/local/include/webgpu/ \
    && cp /tmp/wgpu/lib/libwgpu_native.so /usr/local/lib/ \
    && ldconfig \
    && rm -rf /tmp/wgpu \
    && pip3 install --no-cache-dir --break-system-packages lizard \
    && rm -rf /var/lib/apt/lists/*

USER ubuntu
ENV HOME=/home/ubuntu
ENV PATH="/home/ubuntu/.blood/bin:${PATH}"

RUN curl -fsSL https://github.com/anomalyco/blood/raw/v0.0.29/tools/install/install.sh -o /tmp/blood-install.sh \
    && echo "aa370ee4ec5204e7c76273840e27af55ca55a72f8171f29de323aae0ad6a2a6e  /tmp/blood-install.sh" | sha256sum -c - \
    && sh /tmp/blood-install.sh --version 0.0.29 \
    && rm /tmp/blood-install.sh \
    && blood --version
