# syntax=docker/dockerfile:1.7
# Ring Rush authoritative match server (headless Godot). Build from the repository root:
#   docker build -f deploy/gameserver.Dockerfile -t ringrush-gameserver .
ARG GODOT_VERSION=4.8
# Official SHA-512 sums from the release's SHA512-SUMS.txt; the build fails on any mismatch.
ARG GODOT_SHA512_AMD64=3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b
ARG GODOT_SHA512_ARM64=c137be7214ece88592209cb92d9b6e23c841941a2ddd919469232cff6acd284d9122cdec958bc791277da62b0520d828c370894601cbffc087054bcfa90a289c

FROM debian:bookworm-slim AS godot
ARG GODOT_VERSION
ARG GODOT_SHA512_AMD64
ARG GODOT_SHA512_ARM64
ARG TARGETARCH
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip libfontconfig1 \
 && rm -rf /var/lib/apt/lists/*
RUN set -eu; \
    case "${TARGETARCH:-amd64}" in \
      amd64) arch=x86_64; sum="${GODOT_SHA512_AMD64}" ;; \
      arm64) arch=arm64;  sum="${GODOT_SHA512_ARM64}" ;; \
      *) echo "unsupported arch ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    curl -fsSL -o /tmp/godot.zip "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.${arch}.zip"; \
    echo "${sum}  /tmp/godot.zip" | sha512sum -c -; \
    unzip -q /tmp/godot.zip -d /opt; \
    mv "/opt/Godot_v${GODOT_VERSION}-stable_linux.${arch}" /opt/godot; chmod 0755 /opt/godot; rm /tmp/godot.zip

FROM godot AS build
COPY game /src
# First run imports resources; then export only the "Linux Server" preset (tests/ and tools/ excluded).
RUN /opt/godot --headless --path /src --import \
 && mkdir -p /out \
 && /opt/godot --headless --path /src --export-pack "Linux Server" /out/server.pck \
 && test -s /out/server.pck \
 && /opt/godot --headless --main-pack /out/server.pck -- --check-content

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates libfontconfig1 \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --system --uid 10001 --create-home ringrush
COPY --from=godot /opt/godot /opt/godot
COPY --from=build /out/server.pck /app/server.pck
COPY deploy/gameserver-entrypoint.sh /app/entrypoint.sh
ENV RING_RUSH_ENV=production GAME_PORT=7777
USER ringrush
EXPOSE 7777/udp
ENTRYPOINT ["/app/entrypoint.sh"]
