# local/Dockerfile — for building the image on a workstation. Identical to prd/Dockerfile below
# this header, so a local build is what CI ships; change both together.
#
# One Dockerfile for any Python service built with pip or uv, whatever its layout (src/ or flat,
# one package or several). It decides where the build installs, so nothing depends on the
# application's build happening to write somewhere this file expects:
#   - The builder activates a virtual environment at /opt/venv before the build runs, so
#     `pip install .`, `uv pip install .` and `uv sync` all install into it.
#   - A check step makes sure the entrypoint was installed into that environment, and fails the
#     build with a message naming it if it wasn't.
#   - The runtime stage copies /opt/venv and the repo (/app). It never copies the builder's
#     /usr/local.
# The build context is the repo root; .dockerignore keeps host state (.venv, caches) out of it.
# Lines a team may need to change are marked `CHANGE:`.

# ── Builder: install the application into /opt/venv ──────────────────────────────────────────────
# CHANGE: the Python version. Keep the builder and the runtime on the same minor version; the
# environment links to the interpreter.
FROM python:3.12-slim AS builder
WORKDIR /app
# CHANGE: system packages your dependencies compile against at install time.
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc \
    && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir uv
# The environment the build installs into, active for everything below. uv honors VIRTUAL_ENV for
# `uv pip` and UV_PROJECT_ENVIRONMENT for `uv sync`; pip follows PATH.
ENV VIRTUAL_ENV=/opt/venv \
    UV_PROJECT_ENVIRONMENT=/opt/venv \
    UV_LINK_MODE=copy \
    UV_COMPILE_BYTECODE=1 \
    PATH=/opt/venv/bin:$PATH
RUN python -m venv /opt/venv
# The whole repo, so the build sees whatever layout the project has (src/ or flat, a uv.lock or
# not).
COPY . .
# CHANGE: the build. It runs from the repo root and must install into the active environment, so
# don't pass --system or --target. Equivalents: `pip install --no-cache-dir .`, or
# `uv sync --locked --no-dev` for a project that commits uv.lock.
RUN uv pip install --no-cache .

# ── Check: the entrypoint was installed into the environment ─────────────────────────────────────
# Fails the build naming the entrypoint, instead of failing later on a missing file. The name is
# the console script in pyproject.toml's [project.scripts].
# CHANGE: keep in step with ENTRYPOINT below if you rename the console script.
RUN entry="$(command -v '{{ project-name }}' || true)"; \
    case "$entry" in \
      /opt/venv/*) ;; \
      "") echo "p6m: entrypoint '{{ project-name }}' was not installed by the build step. Declare it under [project.scripts] in pyproject.toml, or change ENTRYPOINT to match." >&2; \
          echo "p6m: console scripts in /opt/venv/bin: $(ls /opt/venv/bin | grep -vE '^(python|pip|activate|Activate|deactivate)' | tr '\n' ' ')" >&2; \
          exit 1 ;; \
      *) echo "p6m: entrypoint '{{ project-name }}' resolved to $entry, outside /opt/venv. The build step must install into the active environment (drop --system / --target)." >&2; \
         exit 1 ;; \
    esac

# ── Runtime: the environment and the repo, nothing else from the builder ─────────────────────────
# CHANGE: keep in step with the builder's Python version.
FROM python:3.12-slim
WORKDIR /app

# CHANGE: system packages the service needs at runtime.
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Non-root user.
RUN addgroup --system --gid 1001 appgroup && \
    adduser --system --uid 1001 --gid 1001 appuser

ENV VIRTUAL_ENV=/opt/venv \
    PATH=/opt/venv/bin:$PATH \
    PYTHONUNBUFFERED=1
COPY --from=builder /opt/venv /opt/venv
# The repo too: editable installs (`uv sync`'s default) and run-from-source apps resolve against it.
COPY --from=builder /app /app

USER appuser

EXPOSE {{ service_port }} {{ management_port }}

# CHANGE: the console script that starts the service (see the check step above).
ENTRYPOINT ["{{ project-name }}"]
