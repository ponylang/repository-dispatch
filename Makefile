IMAGE := ghcr.io/ponylang/repository-dispatch
NIGHTLY_IMAGE := ghcr.io/ponylang/nightly/repository-dispatch
tag ?= $(shell cat VERSION)
DOCKER_BUILD_ARGS ?=
PONYC_FLAGS := -Dlibressl --static
RELEASE_DIR := build/release
LINUX_ARCHIVE := $(RELEASE_DIR)/repository-dispatch-x86-64-unknown-linux.tar.gz

ifeq ($(shell uname -m),x86_64)
PONYC_FLAGS += --cpu x86-64
endif

all: build

build:
	docker build --pull $(DOCKER_BUILD_ARGS) -t "$(IMAGE):$(tag)" .

test-image:
	docker build --pull $(DOCKER_BUILD_ARGS) --target test .

package-linux: build
	test "$$(docker image inspect --format '{{ .Os }}/{{ .Architecture }}' "$(IMAGE):$(tag)")" = linux/amd64
	mkdir -p "$(RELEASE_DIR)/$(tag)/LICENSES"
	container=$$(docker create "$(IMAGE):$(tag)") && \
	  trap 'docker rm "$$container" >/dev/null' EXIT && \
	  docker cp "$$container:/usr/local/bin/repository-dispatch" "$(RELEASE_DIR)/$(tag)/repository-dispatch"
	headers=$$(readelf -l "$(RELEASE_DIR)/$(tag)/repository-dispatch") && \
	  ! printf '%s\n' "$$headers" | grep -q 'INTERP'
	"$(RELEASE_DIR)/$(tag)/repository-dispatch" --ponyhelp >/dev/null
	cp LICENSE "$(RELEASE_DIR)/$(tag)/LICENSE"
	cp -R LICENSES/. "$(RELEASE_DIR)/$(tag)/LICENSES/"
	tar -C "$(RELEASE_DIR)" -czf "$(LINUX_ARCHIVE)" "$(tag)/repository-dispatch" "$(tag)/LICENSE" "$(tag)/LICENSES"
	digest=$$(sha512sum "$(LINUX_ARCHIVE)") && \
	  printf '%s\n' "$${digest%% *}" > "$(LINUX_ARCHIVE).sha512"

push: build
	docker tag "$(IMAGE):$(tag)" "$(IMAGE):latest"
	docker push "$(IMAGE):$(tag)"
	docker push "$(IMAGE):latest"

push-nightly: nightly_tag := $(shell date -u +%Y%m%d)
push-nightly:
	$(MAKE) build IMAGE="$(NIGHTLY_IMAGE)" tag="$(nightly_tag)"
	docker push "$(NIGHTLY_IMAGE):$(nightly_tag)"

deps:
	corral fetch

binary: deps
	corral run -- ponyc $(PONYC_FLAGS) -o build repository-dispatch

test: deps
	corral run -- ponyc --debug $(PONYC_FLAGS) -Ddispatch_tests -o build/test repository-dispatch
	build/test/repository-dispatch --sequential

lint: deps
	corral run -- pony-lint repository-dispatch

.PHONY: all build push push-nightly deps binary test lint test-image package-linux

.PHONY: integration
integration: package-linux
	docker build -f tests/Dockerfile -t repository-dispatch-integration .
	docker run --rm --network none \
	  --add-host api.github.com:127.0.0.1 \
	  -v "$(CURDIR)/$(RELEASE_DIR)/$(tag)/repository-dispatch:/usr/local/bin/repository-dispatch:ro" \
	  repository-dispatch-integration
