# Central PlatformIO + clangd image. Projects never build this: they only use its tag.
# Build it here with: make build   (tag: platformio-oci:<version>-trixie and :latest)
#
# To pin the base by digest: podman pull docker.io/library/python:3.12-slim-trixie, then
#   podman image inspect --format '{{index .RepoDigests 0}}' docker.io/library/python:3.12-slim-trixie
# and pass it with: make build PYTHON_IMAGE=<that value>
ARG PYTHON_IMAGE=docker.io/library/python:3.12-slim-trixie
FROM ${PYTHON_IMAGE}

LABEL org.opencontainers.image.source="https://github.com/stranger74x/platformio-oci" \
      org.opencontainers.image.description="Unofficial OCI container image with hash-pinned PlatformIO and clangd" \
      org.opencontainers.image.licenses="GPL-3.0-or-later"

# clangd and git come from Debian (signed packages). git is needed for git-based lib_deps.
RUN set -eu; \
    export DEBIAN_FRONTEND=noninteractive; \
    apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates clangd git; \
    rm -rf /var/lib/apt/lists/*

# PlatformIO and its dependencies: exact versions with hashes (requirements.txt),
# nothing outside the lock file can be installed here.
COPY requirements.txt /tmp/requirements.txt
RUN set -eu; \
    python -m venv /opt/pio; \
    /opt/pio/bin/pip install --no-cache-dir --require-hashes --no-deps -r /tmp/requirements.txt; \
    rm -f /tmp/requirements.txt

# Pre-create /pio-home and /tmp/dev-home world-writable (sticky bit) so /pio-home
# (bind-mounted or volume-mounted) and ephemeral HOME initialize writable for
# non-root UIDs on both Podman (keep-id) and Docker.
RUN mkdir -p /pio-home /tmp/dev-home && chmod 1777 /pio-home /tmp/dev-home

# /pio-home is mounted from the host (platforms, toolchains, uploaders, cache).
# Telemetry, the udev-rules warning and the new-version check are off. These are the settings
# PlatformIO 6.2 has (pio settings get). There is no auto-update setting: platform and library
# versions only change when you change them (pin them in platformio.ini).
ENV PATH=/opt/pio/bin:$PATH \
    HOME=/tmp/dev-home \
    PLATFORMIO_CORE_DIR=/pio-home \
    PLATFORMIO_SETTING_ENABLE_TELEMETRY=No \
    PLATFORMIO_SETTING_DISABLE_UDEV_RULES_CHECK=Yes \
    PLATFORMIO_SETTING_CHECK_PLATFORMIO_INTERVAL=3650

CMD ["sleep", "infinity"]
