SHELL := /usr/bin/env bash

IMAGE ?= cgr.dev/chainguard/static:latest
OIDC_ISSUER ?= https://token.actions.githubusercontent.com
OIDC_IDENTITY_REGEX ?= ^https://github\.com/chainguard-images/images/\.github/workflows/release\.yaml@refs/heads/main$

.PHONY: help setup tamper-demo clean-demo verify-image test-all

help:
	@echo "Available targets:"
	@echo "  make setup        - Build clean sample archive and SHA256 checksum"
	@echo "  make tamper       - Run controlled failure vs. checksum on archive"
	@echo "  make verify-image - Verify container signature and OIDC claims via Cosign"
	@echo "  make test-all     - Run full local verification suite"
	@echo "  make clean        - Remove generated temporary lab artifacts"

setup:
	@mkdir -p fixtures/work
	@printf '#!/bin/sh\necho "Running legitimate shop helper v1.0"\n' > fixtures/work/helper.sh
	@chmod +x fixtures/work/helper.sh
	@tar -czf fixtures/sample-tool.tar.gz -C fixtures/work helper.sh
	@(cd fixtures && sha256sum sample-tool.tar.gz > sample-tool.tar.gz.sha256)
	@rm -rf fixtures/work
	@echo "Generated clean fixtures/sample-tool.tar.gz and checksum."

tamper: setup
	@./scripts/simulate-tamper.sh
	@echo "--- Controlled Failure (unverified execution) ---"
	@./scripts/bad-preflight.sh fixtures/sample-tool.tar.gz
	@echo "--- Clean Solution (SHA256 gate) ---"
	@if ./scripts/verify-artifact.sh archive fixtures/sample-tool.tar.gz fixtures/sample-tool.tar.gz.sha256; then \
		echo "ERROR: tampered archive should have been blocked"; \
		exit 1; \
	else \
		echo "Blocked tampered archive as expected."; \
	fi
	@$(MAKE) setup
	@./scripts/verify-artifact.sh archive fixtures/sample-tool.tar.gz fixtures/sample-tool.tar.gz.sha256

verify-image:
	@./scripts/verify-artifact.sh image "$(IMAGE)" "$(OIDC_ISSUER)" "$(OIDC_IDENTITY_REGEX)"

test-all: tamper verify-image
	@echo "All local pre-flight checks passed."

clean:
	@rm -rf fixtures/sample-tool.tar.gz fixtures/sample-tool.tar.gz.sha256 fixtures/work /tmp/preflight-bad-out /tmp/preflight-good-out
	@rmdir fixtures 2>/dev/null || true
	@echo "Cleaned temporary lab artifacts."