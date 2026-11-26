# syntax=docker/dockerfile:1.7
# One multi-stage Dockerfile for both sides (spec §9.3). Cloud Build and CI build `runner`.

ARG NODE_IMAGE=node:24-bookworm-slim
ARG PYTHON_IMAGE=python:3.13-slim-bookworm
ARG UV_IMAGE=ghcr.io/astral-sh/uv:0.13.10

FROM ${UV_IMAGE} AS uv

# ---------------------------------------------------------------- backend
FROM ${PYTHON_IMAGE} AS backend-base
COPY --from=uv /uv /uvx /usr/local/bin/
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    UV_LINK_MODE=copy \
    UV_COMPILE_BYTECODE=0 \
    UV_PROJECT_ENVIRONMENT=/opt/venv \
    PATH=/opt/venv/bin:$PATH
WORKDIR /app/backend

FROM backend-base AS backend-deps
COPY backend/pyproject.toml backend/uv.lock ./
RUN --mount=type=cache,target=/root/.cache/uv uv sync --frozen --no-install-project

FROM backend-deps AS backend-dev
# Source is bind-mounted by compose.
CMD ["uvicorn", "app.asgi:app", "--host", "0.0.0.0", "--port", "8000", "--reload"]

FROM backend-deps AS backend-test
COPY backend/ ./
RUN ruff check . && ruff format --check . && mypy && pytest

FROM backend-base AS backend-prod-deps
COPY backend/pyproject.toml backend/uv.lock ./
RUN --mount=type=cache,target=/root/.cache/uv uv sync --frozen --no-install-project --no-dev

# ---------------------------------------------------------------- frontend
FROM ${NODE_IMAGE} AS frontend-deps
WORKDIR /app/frontend
COPY frontend/package.json frontend/package-lock.json ./
RUN --mount=type=cache,target=/root/.npm npm ci

FROM frontend-deps AS frontend-dev
ENV NEXT_TELEMETRY_DISABLED=1
CMD ["npm", "run", "dev"]

FROM frontend-deps AS frontend-test
ENV NEXT_TELEMETRY_DISABLED=1
COPY frontend/ ./
RUN npm run lint && npm run typecheck && npm run test

FROM frontend-deps AS frontend-builder
ENV NEXT_TELEMETRY_DISABLED=1
COPY frontend/ ./
RUN npm run build

# ---------------------------------------------------------------- emulators
# firebase-tools 15 needs Java 21+, which Debian trixie provides.
FROM node:24-trixie-slim AS emulators
RUN apt-get update \
 && apt-get install -y --no-install-recommends openjdk-21-jre-headless \
 && rm -rf /var/lib/apt/lists/*
RUN npm install -g firebase-tools@15.37.0
# Bake the emulator binaries in, so starting the stack needs no network.
RUN firebase setup:emulators:firestore && firebase setup:emulators:storage && firebase setup:emulators:ui
WORKDIR /workspace

# ---------------------------------------------------------------- runner
FROM ${PYTHON_IMAGE} AS runner
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH=/opt/venv/bin:$PATH \
    STATIC_DIR=/app/static \
    PORT=8080
RUN useradd --system --uid 10001 --no-create-home app
COPY --from=backend-prod-deps /opt/venv /opt/venv
WORKDIR /app/backend
COPY backend/app ./app
COPY --from=frontend-builder /app/frontend/out /app/static
USER 10001
EXPOSE 8080
CMD ["sh", "-c", "exec uvicorn app.asgi:app --host 0.0.0.0 --port ${PORT} --proxy-headers --forwarded-allow-ips='*' --no-server-header"]
