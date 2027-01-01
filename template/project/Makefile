# PlatformIO dev container (project template). The project name is the directory name.
# In .ilmek.toml use {name}-dev as the container and /workspaces/{name} as the mount.
#
# Scope: compilation, compiledb, and clangd run in the container.
# Flashing and serial monitoring are host-side concerns and are intentionally not handled here.
NAME             := $(notdir $(CURDIR))
# Override as needed:
#   CONTAINER_ENGINE=docker            # or nerdctl, finch, ...
#   COMPOSE_CMD="docker-compose"       # standalone compose binary if needed
#   COMPOSE_OVERRIDE=                  # empty for base compose.yaml only (e.g. VM engines)
#   FORCE=1 make dev-rebuild           # force fresh image build (with dev/Containerfile)
CONTAINER_ENGINE ?= podman
COMPOSE_CMD      ?= $(CONTAINER_ENGINE) compose
COMPOSE_OVERRIDE ?= compose.$(if $(findstring podman,$(notdir $(CONTAINER_ENGINE))),podman,docker).yaml
COMPOSE_FILES     = -f compose.yaml $(if $(COMPOSE_OVERRIDE),-f $(COMPOSE_OVERRIDE))
FORCE            ?=

# Central image: published by platformio-oci to GHCR (never built here).
# Pin a version tag such as ghcr.io/stranger74x/platformio-oci:6.2.0-trixie to stay on one
# version, or override with BASE_IMAGE=localhost/platformio-oci:latest for a local build.
BASE_IMAGE ?= ghcr.io/stranger74x/platformio-oci:latest
# Shared PlatformIO cache (platforms, toolchains, uploaders): a host directory so host-side
# upload/monitor tools can reuse it directly. Set PIO_HOME in your shell (fish: set -gx PIO_HOME <dir>)
# or the XDG default below is used. For an untrusted project use another path: make dev-down dev-up PIO_HOME=/path
PIO_HOME   ?= $(or $(XDG_DATA_HOME),$(HOME)/.local/share)/pio-home
# Environment name from platformio.ini. Empty: PlatformIO's own default (default_envs, or all).
PIO_ENV    ?=

DEV_CONTAINER := $(NAME)-dev
# Runs the central image as it is. For a project image built from dev/Containerfile:
# switch to the second line, uncomment dev-build below and the ./dev mount in compose.yaml.
DEV_IMAGE     := $(BASE_IMAGE)
# DEV_IMAGE   := localhost/$(shell NAME='$(subst ','\'',$(NAME))' sh -c 'printf "%s" "$$NAME" | LC_ALL=C tr "[:upper:]" "[:lower:]"')-dev:local
DEV_DIR       := /workspaces/$(NAME)
EXEC          := $(CONTAINER_ENGINE) exec -w "$(DEV_DIR)" "$(DEV_CONTAINER)"
# Compose reads its names from here: compose.yaml + optional engine override
COMPOSE        = DEV_IMAGE="$(DEV_IMAGE)" DEV_CONTAINER="$(DEV_CONTAINER)" DEV_DIR="$(DEV_DIR)" PIO_HOME="$(PIO_HOME)" DEV_UID=$$(id -u) DEV_GID=$$(id -g) \
                 $(COMPOSE_CMD) $(COMPOSE_FILES)

.DEFAULT_GOAL := help
.PHONY: help dev-up dev-down dev-shell dev-rebuild require-dev-container \
        build compiledb pio
# .PHONY: dev-build

# Project image on top of the central one, only when dev/Containerfile exists (FROM the
# central image). To enable: remove the leading # (keep the tab), add dev-build as a
# prerequisite of dev-up. The hash covers dev/Containerfile and the base image id, so a
# new latest rebuilds it too. Pass FORCE=1 to pull fresh base images and rebuild without cache.
# If the Containerfile COPYs files: hash them as well.
# dev/Containerfile starts with: ARG BASE=ghcr.io/stranger74x/platformio-oci:latest, FROM ${BASE}
# dev-build: ## build the project image if dev/Containerfile changed (FORCE=1 to rebuild)
#	@set -eu; \
#	base=$$($(CONTAINER_ENGINE) image inspect -f '{{.Id}}' "$(BASE_IMAGE)"); \
#	want=$$( { cat dev/Containerfile; echo "$$base"; } | { sha256sum 2>/dev/null || shasum -a 256; } | cut -c1-16); \
#	[ -n "$$want" ] || { echo "failed to hash dev/Containerfile" >&2; exit 1; }; \
#	have=$$($(CONTAINER_ENGINE) image inspect -f '{{if .Config}}{{with .Config.Labels}}{{index . "dev.recipe"}}{{end}}{{end}}' "$(DEV_IMAGE)" 2>/dev/null || true); \
#	if [ -z "$(FORCE)" ] && [ "$$want" = "$$have" ]; then echo "$(DEV_IMAGE) is up to date"; exit 0; fi; \
#	old=$$($(CONTAINER_ENGINE) image inspect -f '{{.Id}}' "$(DEV_IMAGE)" 2>/dev/null || true); \
#	log=$$(mktemp); trap 'rm -f "$$log"' EXIT; \
#	echo "building $(DEV_IMAGE)"; \
#	if ! $(CONTAINER_ENGINE) build $(if $(FORCE),--pull=true --no-cache) --build-arg BASE="$(BASE_IMAGE)" --label "dev.recipe=$$want" -t "$(DEV_IMAGE)" -f dev/Containerfile dev >"$$log" 2>&1; then cat "$$log"; exit 1; fi; \
#	new=$$($(CONTAINER_ENGINE) image inspect -f '{{.Id}}' "$(DEV_IMAGE)"); \
#	if [ -n "$$old" ] && [ "$$old" != "$$new" ]; then $(CONTAINER_ENGINE) rmi "$$old" >/dev/null 2>&1 || true; fi; \
#	echo "built $(DEV_IMAGE)"

# dev-up: dev-build
dev-up: ## start the dev container
	mkdir -p "$(PIO_HOME)"
	$(COMPOSE) up -d

dev-down: ## stop and remove the dev container
	$(COMPOSE) down

dev-shell: require-dev-container ## open a shell in the dev container
	$(CONTAINER_ENGINE) exec -it -w "$(DEV_DIR)" "$(DEV_CONTAINER)" bash

dev-rebuild: ## recreate the container (e.g. after pulling a newer BASE_IMAGE)
	@$(MAKE) --no-print-directory dev-down
	@$(MAKE) --no-print-directory dev-up

require-dev-container:
	@[ "$$($(CONTAINER_ENGINE) inspect --type container -f '{{.State.Running}}' "$(DEV_CONTAINER)" 2>/dev/null)" = true ] || { echo "$(DEV_CONTAINER) is not running: make dev-up"; exit 1; }

help: ## show this list (flashing and serial monitor are host-side, not handled here)
	@echo "engine: $(CONTAINER_ENGINE) ($(COMPOSE_CMD) $(COMPOSE_FILES))"
	@echo "variables: CONTAINER_ENGINE=podman|docker|..., COMPOSE_CMD='<engine> compose'"
	@echo "           COMPOSE_OVERRIDE=compose.podman.yaml|compose.docker.yaml|''"
	@echo "           BASE_IMAGE=$(BASE_IMAGE)"
	@echo "           PIO_HOME=$(PIO_HOME), PIO_ENV=<env>"
	@echo
	@awk -F':.*## ' '/^[a-zA-Z0-9_.-]+:.*## /{printf "  %-14s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

# --- PlatformIO commands: run on the host, executed in the container through $(EXEC) ---

build: require-dev-container ## compile (PIO_ENV=<name> for one environment)
	$(EXEC) pio run $(if $(PIO_ENV),-e "$(PIO_ENV)")

# writes the compilation database for clangd (usually under .pio/build/<env>/)
compiledb: require-dev-container ## refresh compile_commands.json for clangd
	$(EXEC) pio run -t compiledb $(if $(PIO_ENV),-e "$(PIO_ENV)")

pio: require-dev-container ## any pio command: make pio ARGS="pkg search dht"
	$(EXEC) pio $(ARGS)
