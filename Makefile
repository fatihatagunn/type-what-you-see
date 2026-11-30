# Everything runs in containers (spec §9.2). Host tools: docker, gcloud, gh, git.
SHELL := /bin/bash
.DEFAULT_GOAL := help

COMPOSE := docker compose
TOOLS := $(COMPOSE) --profile tools run --rm --no-deps
SERVICE ?= backend

.PHONY: help up down logs lint test test-backend test-frontend test-integration e2e test-shell \
        tools-build shell install openapi check-openapi prod build-runner tf-check gcp-shared-setup \
        gcp-test-setup gcp-prod-setup gcp-env-setup gcp-firestore-rules gcp-hosts deploy rollback \
        event-mode-on event-mode-off gcp-test-reset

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

test: test-backend test-frontend test-shell ## Lint, typecheck and unit tests (what CI runs)

test-shell: ## Shell scripts: shellcheck (in a container)
	docker run --rm -v "$$PWD:/mnt" -w /mnt koalaman/shellcheck:v0.11.0 -x scripts/gcp/*.sh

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

TF_IMAGE := hashicorp/terraform:1.17.2
TF_ROOTS := shared production test
tf-check: ## Terraform fmt -check and validate, in a container
	@docker run --rm -v "$$PWD/infra/terraform:/tf" -w /tf $(TF_IMAGE) fmt -check -recursive
	@if grep -rq 'aiplatform' infra/terraform --include='*.tf' --exclude='apis.tf'; then \
	  echo "Vertex AI must not appear in Terraform (spec §1.3)." >&2; exit 1; fi
	@for root in $(TF_ROOTS); do \
	  [ -d infra/terraform/$$root ] || continue; \
	  echo "validate $$root"; \
	  docker run --rm -v "$$PWD/infra/terraform:/tf" -w /tf/$$root -e TF_DATA_DIR=/tmp/tf --entrypoint sh $(TF_IMAGE) \
	    -c 'terraform init -backend=false -input=false >/dev/null && terraform validate' || exit 1; \
	done

gcp-shared-setup: ## Plan the shared root, ask, then apply the saved plan (needs approval, §1.2)
	scripts/gcp/terraform.sh shared plan
	@read -r -p "Apply this plan to the app project? Type 'apply': " a; [ "$$a" = apply ]
	scripts/gcp/terraform.sh shared apply
	scripts/gcp/terraform.sh shared output

# ENVIRONMENT selects the environment for the gcp-* and deploy targets (spec §10.9.2).
ENVIRONMENT ?= production
export ENVIRONMENT

gcp-test-setup: ## Test: Terraform plan, ask, apply, then rules, domains, GitHub (needs approval)
	$(MAKE) gcp-env-setup ENVIRONMENT=test

gcp-prod-setup: ## Production: Terraform plan, ask, apply, then rules, domains, GitHub (needs approval)
	$(MAKE) gcp-env-setup ENVIRONMENT=production

gcp-env-setup:
	scripts/gcp/terraform.sh $(ENVIRONMENT) plan
	@read -r -p "Apply this plan to $(ENVIRONMENT)? Type 'apply': " a; [ "$$a" = apply ]
	scripts/gcp/terraform.sh $(ENVIRONMENT) apply
	scripts/gcp/deploy-firestore.sh --rules
	scripts/gcp/deploy-firestore.sh --indexes-only
	scripts/gcp/auth-domains.sh
	scripts/gcp/github-setup.sh
	@echo "Hosts in $(ENVIRONMENT):"; scripts/gcp/hosts.sh list
	@echo "Add a host with: ENVIRONMENT=$(ENVIRONMENT) make gcp-hosts ACTION=add EMAIL=<address>"

gcp-firestore-rules: ## Deploy Firestore rules for ENVIRONMENT (test first; production needs approval)
	scripts/gcp/deploy-firestore.sh --rules

gcp-hosts: ## Host allowlist for ENVIRONMENT: ACTION=list|add|remove EMAIL=...
	scripts/gcp/hosts.sh $(or $(ACTION),list) $(EMAIL)

deploy: ## Deploy HEAD: ENVIRONMENT=test make deploy, or make deploy (production, needs approval)
	scripts/gcp/local-deploy.sh

rollback: ## Production: send traffic back to the previous revision (needs approval; refused during a hold)
	ENVIRONMENT=production scripts/gcp/rollback.sh

event-mode-on: ## Production: deploy freeze on, 1 warm instance (needs approval; refused during a hold)
	ENVIRONMENT=production scripts/gcp/event-mode.sh on

event-mode-off: ## Production: scale to zero again and lift the deploy freeze (needs approval)
	ENVIRONMENT=production scripts/gcp/event-mode.sh off

gcp-test-reset: ## Wipe test data except the host allowlist: CONFIRM=test make gcp-test-reset
	ENVIRONMENT=test scripts/gcp/test-reset.sh
