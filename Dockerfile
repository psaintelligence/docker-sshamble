# syntax=docker/dockerfile:1

# https://hub.docker.com/_/golang/tags
FROM docker.io/library/golang:1.27-trixie@sha256:9e90ede802d84ae4c908cea5ebd9751386bd5c925d94e51c45b38844341e4e50 AS build

# https://github.com/runZeroInc/sshamble/tags
ARG COMMIT_TAG="v0.5.2"
ARG SOURCE_REPO="https://github.com/runZeroInc/sshamble.git"

WORKDIR /build

ARG TARGETOS
ARG TARGETARCH

RUN set -eux && \
    SOURCE_COMMIT_ID="${COMMIT_TAG#*+}" && \
    SOURCE_TAG_BRANCH="${COMMIT_TAG%%+*}" && \
    if [ "${SOURCE_COMMIT_ID}" != "${COMMIT_TAG}" ] && [ -n "${SOURCE_COMMIT_ID}" ]; then \
        git clone --config advice.detachedHead=false --branch "${SOURCE_TAG_BRANCH}" "${SOURCE_REPO}" /build && \
        git reset --hard "${SOURCE_COMMIT_ID}"; \
    else \
        git clone --config advice.detachedHead=false --depth 1 --branch "${SOURCE_TAG_BRANCH}" "${SOURCE_REPO}" /build; \
    fi && \
    git log -n 1 && \
    CGO_ENABLED=0 GOOS="${TARGETOS:-linux}" GOARCH="${TARGETARCH:-amd64}" go build -ldflags="-s -w" -o /build/sshamble . && \
    /build/sshamble -h

# https://hub.docker.com/_/debian/tags
FROM docker.io/library/debian:trixie-slim@sha256:353279db7fe205451ab3aaf24621c31ce51c344b72fc8a1e9e8003dc03833747 AS badkeys

COPY --from=build /build/sshamble /usr/local/bin/sshamble

# hadolint ignore=DL3008
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    rm -f /etc/apt/apt.conf.d/docker-clean && \
    export DEBIAN_FRONTEND=noninteractive && \
    apt-get update && \
    apt-get install -y --no-install-recommends ca-certificates && \
    /usr/local/bin/sshamble badkeys-update && \
    mv /root/.cache/badkeys /badkeys && \
    chmod -R a+rX /badkeys && \
    rm -rf /var/lib/apt/lists/*

# https://hub.docker.com/_/debian/tags
FROM docker.io/library/debian:trixie-slim@sha256:353279db7fe205451ab3aaf24621c31ce51c344b72fc8a1e9e8003dc03833747 AS production

# hadolint ignore=DL3008
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    rm -f /etc/apt/apt.conf.d/docker-clean && \
    export DEBIAN_FRONTEND=noninteractive && \
    apt-get update && \
    apt-get upgrade -y --no-install-recommends && \
    apt-get install -y --no-install-recommends ca-certificates && \
    apt-get autoremove -y && \
    rm -rf /var/lib/apt/lists/* && \
    groupadd --gid 10001 sshamble && \
    useradd --uid 10001 --gid 10001 --create-home --shell /usr/sbin/nologin sshamble

COPY --from=build /build/sshamble /usr/local/bin/sshamble
COPY --from=badkeys /badkeys /badkeys

RUN mkdir -p /.cache /home/sshamble/.cache /root/.cache && \
    ln -s /badkeys /.cache/badkeys && \
    ln -s /badkeys /home/sshamble/.cache/badkeys && \
    ln -s /badkeys /root/.cache/badkeys && \
    chown -h 10001:10001 /home/sshamble/.cache/badkeys && \
    chown 10001:10001 /home/sshamble/.cache

USER 10001:10001

# Build metadata for OCI labels (placed late to preserve layer cache)
ARG COMMIT_REF="unknown"
ARG COMMIT_HASH="unknown"
ARG BUILD_DATE="unknown"

LABEL org.opencontainers.image.title="Docker SSHamble" \
      org.opencontainers.image.description="Non-root Debian container packaging runZeroInc/sshamble SSH security scanner with pre-fetched badkeys cache" \
      org.opencontainers.image.authors="Nicholas de Jong <ndejong@psaintelligence.com>" \
      org.opencontainers.image.vendor="PSA Intelligence" \
      org.opencontainers.image.source="https://github.com/psaintelligence/docker-sshamble" \
      org.opencontainers.image.url="https://github.com/psaintelligence/docker-sshamble" \
      org.opencontainers.image.documentation="https://github.com/psaintelligence/docker-sshamble#readme" \
      org.opencontainers.image.licenses="Apache-2.0" \
      org.opencontainers.image.version="${COMMIT_REF}" \
      org.opencontainers.image.revision="${COMMIT_HASH}" \
      org.opencontainers.image.created="${BUILD_DATE}"

HEALTHCHECK --interval=60s --timeout=5s --start-period=5s --retries=3 \
  CMD ["/usr/local/bin/sshamble", "-h"]

ENTRYPOINT ["/usr/local/bin/sshamble"]
