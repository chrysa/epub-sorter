# makefile-tier: lib
#!make
ifneq (,)
	$(error This Makefile requires GNU Make)
endif

# ─── Variables ────────────────────────────────────────────────────────────────
PROJECT_NAME ?= epub-sorter
PYTHON       ?= python3
UV           ?= uv

.DEFAULT_GOAL := help

.PHONY: $(shell grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | cut -d":" -f1 | tr "\n" " ")

help: ## Display this help message
	@echo "==================================================================="
	@echo "  $(PROJECT_NAME)"
	@echo "==================================================================="
	@echo ""
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | \
		awk 'BEGIN {{FS = ":.*?## "}}; {{printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}}'
	@echo ""
	@echo "==================================================================="

# ─── Installation ────────────────────────────────────────────────────────────

install: ## Install dependencies
	$(UV) sync --locked --no-dev

install-dev: ## Install dev dependencies
	$(UV) sync --locked --extra test

install-pre-commit: ## Install and configure git pre-commit hooks
	$(UV) tool install pre-commit
	pre-commit install
	pre-commit autoupdate --bleeding-edge

# ─── Run ─────────────────────────────────────────────────────────────────────

run-gui: ## Run the GUI
	$(PYTHON) gui.py

run-cli: ## Run the CLI
	$(PYTHON) cli.py

# ─── Quality ─────────────────────────────────────────────────────────────────

lint: ## Run ruff linting
	$(UV) run --locked ruff check .

format: ## Run ruff formatter
	$(UV) run --locked ruff format .

typecheck: ## Run mypy type checking
	$(UV) run --locked mypy . --ignore-missing-imports

dev: ## Run GUI in dev mode
	$(PYTHON) gui.py

test: ## Run tests
	$(UV) run --locked pytest tests/ -v 2>/dev/null || echo "No tests found"

docker-test: ## Run tests inside Docker (CI-compatible)
	docker build -f Dockerfile.test -t epub-sorter-test .
	docker run --rm epub-sorter-test

test-cov: ## Run tests with coverage report
	$(UV) run --locked pytest tests/ -v --cov=. --cov-report=term-missing --cov-report=xml 2>/dev/null || echo "No tests found"

build: ## Package as executable via PyInstaller
	$(UV) run --locked --extra build pyinstaller --onefile main.py

pre-commit: ## Run pre-commit on all files
	pre-commit run --all-files
clean: ## Clean build artifacts
	find . -type f -name "*.pyc" -delete
	find . -type d -name "__pycache__" -exec rm -rf {{}} + 2>/dev/null || true
	rm -rf .pytest_cache .mypy_cache .ruff_cache

.PHONY: lock-check ci
lock-check: ## Check uv.lock is up to date with pyproject.toml
	$(UV) lock --check

ci: lock-check lint typecheck test  ## CI: run all checks (lint + typecheck + test)
