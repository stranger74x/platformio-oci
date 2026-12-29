# Builds the central PlatformIO OCI image. Nothing here runs PlatformIO Home or keeps data.
CONTAINER_ENGINE ?= podman
IMAGE            ?= localhost/platformio-oci
PIO_VERSION      := $(shell sed -n 's/^platformio==\([^ ]*\).*/\1/p' requirements.txt)
TAG              := $(PIO_VERSION)-trixie
PYTHON_IMAGE     ?= docker.io/library/python:3.12-slim-trixie
# lock only: pinned uv, and releases newer than 14 days are ignored (a bad release is
# usually caught within days)
UV_VERSION       ?= 0.11.32
CUTOFF           ?= $(shell date -d '14 days ago' +%F)
BUILD_FLAGS      ?=
TEMPLATE_DIR     ?= $(or $(XDG_CONFIG_HOME),$(HOME)/.config)/ilmek/templates/platformio

.DEFAULT_GOAL := help
.PHONY: help build refresh lock install-template

help: ## list the targets
	@awk -F':.*## ' '/^[a-zA-Z0-9_.-]+:.*## /{printf "  %-18s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

build: ## build the image: <IMAGE>:<version>-trixie and <IMAGE>:latest
	@[ -n "$(PIO_VERSION)" ] || { echo "requirements.txt has no platformio pin: make lock"; exit 1; }
	$(CONTAINER_ENGINE) build $(BUILD_FLAGS) --build-arg PYTHON_IMAGE=$(PYTHON_IMAGE) -t $(IMAGE):$(TAG) -t $(IMAGE):latest -f Containerfile .

refresh: ## rebuild from scratch: new apt updates, newer base image (podman flags)
	$(MAKE) build BUILD_FLAGS="--no-cache --pull=newer"

lock: ## re-resolve requirements.txt from requirements.in (hashes, 14-day cutoff)
	$(CONTAINER_ENGINE) run --rm -v $(CURDIR):/w:z -w /w $(PYTHON_IMAGE) sh -c \
	  'pip install --quiet uv==$(UV_VERSION) && uv pip compile requirements.in --generate-hashes --python-version 3.12 --python-platform x86_64-manylinux_2_28 --exclude-newer $(CUTOFF) -o requirements.txt'

install-template: ## install template/ into ~/.config/ilmek/templates/platformio
	mkdir -p $(TEMPLATE_DIR)
	cp -r template/. $(TEMPLATE_DIR)/
	@echo "installed template to $(TEMPLATE_DIR)"
	@echo "next: run 'ilmek init -t platformio' in a PlatformIO project"
