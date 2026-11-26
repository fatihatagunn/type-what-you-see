# Everything runs in containers (spec §9.2). Host tools: docker, gcloud, gh, git.
SHELL := /bin/bash
.DEFAULT_GOAL := help

COMPOSE := docker compose
TOOLS := $(COMPOSE) --profile tools run --rm --no-deps
SERVICE ?= backend

.PHONY: help up down logs lint test test-backend test-frontend test-integration e2e \
        tools-build shell install openapi check-openapi prod build-runner tf-check

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-18s\033[0m %s\n",$$1,$$2}'

up: ## Start the dev stack (http://localhost:8080) with hot reload and emulators
	@mkdir -p .emulator-data
	$(COMPOSE) up --build -d proxy
	@echo "App: http://localhost:8080  ·  Emulator UI: http://localhost:4200"

down: ## Stop the dev stack
	$(COMPOSE) down

logs: ## Follow dev stack logs
	$(COMPOSE) logs -f

test: test-backend test-frontend ## Lint, typecheck and unit tests (what CI runs)

test-backend: ## Backend: ruff, mypy, pytest (in the backend-test image)
	docker build --target backend-test -t twys-backend-test .

test-frontend: ## Frontend: eslint, prettier, tsc, vitest (in the frontend-test image)
	docker build --target frontend-test -t twys-frontend-test .

lint: ## Lint both sides in the dev containers
	$(TOOLS) backend-tools sh -c 'ruff check . && ruff format --check .'
	$(TOOLS) frontend-tools npm run lint

test-integration: ## Backend integration and security-rules tests against the emulators
	@echo "Integration and rules tests arrive with M1 (spec §11)."

e2e: ## Playwright against the compose stack
	@echo "E2E tests arrive with M1 (spec §11)."

shell: ## Open a shell in a dev container: make shell SERVICE=frontend
	$(COMPOSE) run --rm --no-deps $(SERVICE) sh

install: ## Reinstall dependencies inside the dev containers
	$(TOOLS) backend-tools uv sync --frozen
	$(TOOLS) frontend-tools npm ci

tools-build:
	@$(COMPOSE) --profile tools build --quiet backend-tools frontend-tools

openapi: tools-build ## Export the OpenAPI schema and regenerate frontend/src/lib/api/schema.d.ts
	$(TOOLS) backend-tools python -m scripts.export_openapi openapi.json
	$(TOOLS) frontend-tools npm run -s openapi

check-openapi: openapi ## Fail if the generated API types are out of date
	@git diff --exit-code -- frontend/src/lib/api/schema.d.ts \
	  || (echo "Generated API types are out of date: run 'make openapi' and commit." >&2; exit 1)

build-runner: ## Build the production image locally (never pushed)
	docker build --target runner -t twys-runner .

prod: build-runner ## Run the production image locally against the emulators
	@mkdir -p .emulator-data
	$(COMPOSE) up -d emulators
	docker run --rm -it --network twys_default -p 8090:8080 \
	  -e ENVIRONMENT=local -e ENVIRONMENT_LABEL="local · prod image" -e GCP_PROJECT_ID=demo-twys \
	  -e FIREBASE_AUTH_EMULATOR_HOST=emulators:9299 -e FIRESTORE_EMULATOR_HOST=emulators:8281 \
	  -e STORAGE_EMULATOR_HOST=http://emulators:9399 -e VERTEX_MODE=fake twys-runner

TF_IMAGE := hashicorp/terraform:1.14
tf-check: ## Terraform fmt -check and validate, in a container
	@if [ -d infra/terraform/shared ]; then \
	  docker run --rm -v "$$PWD/infra/terraform:/tf" -w /tf $(TF_IMAGE) fmt -check -recursive; \
	  for root in shared production test; do \
	    docker run --rm -v "$$PWD/infra/terraform:/tf" -w /tf/$$root $(TF_IMAGE) \
	      sh -c 'terraform init -backend=false -input=false >/dev/null && terraform validate'; \
	  done; \
	else echo "No Terraform roots yet."; fi
