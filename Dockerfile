# syntax = docker/dockerfile:1.7
FROM ubuntu:24.04@sha256:786a8b558f7be160c6c8c4a54f9a57274f3b4fb1491cf65146521ae77ff1dc54 AS build

RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    unzip \
    xz-utils \
    clang \
    cmake \
    ninja-build \
    libgtk-3-dev \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.27.4-stable.tar.xz \
    | tar xJ -C /opt

ENV PATH=/opt/flutter/bin:$PATH

RUN git config --global --add safe.directory /opt/flutter \
  && flutter config --enable-linux-desktop --no-analytics

WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN --mount=type=cache,target=/root/.pub-cache \
    flutter pub get

COPY . .

RUN --mount=type=cache,target=/root/.pub-cache \
    flutter build linux --release

FROM ubuntu:24.04@sha256:786a8b558f7be160c6c8c4a54f9a57274f3b4fb1491cf65146521ae77ff1dc54 AS runtime

RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update && apt-get install -y --no-install-recommends \
    libgtk-3-0 \
    libx11-6 \
    libxcb1 \
    libxkbcommon0 \
    libglib2.0-0 \
    libpango-1.0-0 \
    libcairo2 \
    libgdk-pixbuf2.0-0 \
    libatk1.0-0 \
    libasound2t64 \
    liblzma5 \
    libgl1 \
    libegl1 \
    libgles2 \
    libglx-mesa0 \
    libegl-mesa0 \
    libgl1-mesa-dri \
    libglib2.0-bin \
    gsettings-desktop-schemas \
    adwaita-icon-theme \
    && rm -rf /var/lib/apt/lists/*

# /data must belong to the app's user before VOLUME, or it stays root's and
# the app cannot save anything.
RUN groupadd -r pintdex && useradd -r -g pintdex -d /data -s /sbin/nologin pintdex \
  && mkdir -p /data && chown pintdex:pintdex /data

COPY --from=build --chown=pintdex:pintdex /app/build/linux/x64/release/bundle /app

ENV HOME=/data
# Flutter draws with OpenGL; a container has no GPU unless one is passed in,
# so render in software.
ENV LIBGL_ALWAYS_SOFTWARE=1

VOLUME /data

USER pintdex

HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD ["test", "-f", "/app/pintdex"]

ENTRYPOINT ["/app/pintdex"]
