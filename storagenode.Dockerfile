# syntax=docker/dockerfile:1.7

FROM --platform=$BUILDPLATFORM node:24.11.1 AS dashboard
WORKDIR /src/web/storagenode
COPY web/storagenode/package*.json ./
RUN --mount=type=cache,target=/root/.npm npm ci
COPY web/storagenode/ ./
RUN npm run build

FROM golang:1.26.0-bookworm AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN --mount=type=cache,target=/go/pkg/mod go mod download
COPY . .
COPY --from=dashboard /src/web/storagenode/dist/ ./web/storagenode/dist/
ARG BUILD_VERSION
ARG BUILD_COMMIT
ARG BUILD_DATE
RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=1 go build -trimpath -ldflags " \
    -X storj.io/common/version.buildVersion=${BUILD_VERSION} \
    -X storj.io/common/version.buildCommitHash=${BUILD_COMMIT} \
    -X storj.io/common/version.buildTimestamp=${BUILD_DATE} \
    -X storj.io/common/version.buildRelease=${BUILD_VERSION:+true}" \
    -o /out/ ./cmd/storagenode ./cmd/identity

FROM debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*
COPY --from=build /out/ /usr/local/bin/
COPY LICENSE /usr/share/doc/storagenode/LICENSE
EXPOSE 28967/tcp 28967/udp 14002/tcp
ENTRYPOINT ["storagenode", "--defaults=release", "--config-dir=/app/config", "--identity-dir=/app/identity"]
CMD ["run", "--console.address=:14002"]
