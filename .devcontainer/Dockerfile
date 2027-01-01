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
ENV PATH="/home/ubuntu/.local/share/mise/shims:/home/ubuntu/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

RUN case "$(uname -m)" in \
        x86_64) mise_arch=linux-x64; mise_sha=cf101073270391efedef26d4045b2b5b6a7f03972de11ba0ae62f10a31e4244b ;; \
        aarch64) mise_arch=linux-arm64; mise_sha=c7b320bb0a87cc21fd2972b874a57ae4c629844eb29f307e0240e3150f3d90c2 ;; \
        *) echo "no pinned mise for $(uname -m)" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://github.com/jdx/mise/releases/download/v2026.12.23/mise-v2026.12.23-$mise_arch.tar.gz" -o /tmp/mise.tar.gz \
    && echo "$mise_sha  /tmp/mise.tar.gz" | sha256sum -c - \
    && tar -xzf /tmp/mise.tar.gz -C /tmp \
    && mkdir -p /home/ubuntu/.local/bin \
    && install -m 755 /tmp/mise/bin/mise /home/ubuntu/.local/bin/mise \
    && rm -rf /tmp/mise /tmp/mise.tar.gz

COPY --chown=ubuntu:ubuntu mise.toml mise.lock /tmp/bloodytube-mise/
RUN cd /tmp/bloodytube-mise && mise trust --yes && mise install --locked \
    && mise exec -- blood --version \
    && rm -rf /tmp/bloodytube-mise
