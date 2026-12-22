# J2ME content pak for Leaf.
#
# A clean clone of this repository plus Docker, make, and python3 is the whole
# toolchain. Nothing here reaches outside the repository: no sibling checkouts,
# no UMRK workspace layout, no locally built images. If a target of yours needs
# a path starting with ../, it does not belong in this file.
#
#   make core             build the pinned FreeJ2ME-Plus libretro core (mlp1)
#   make runtime          build the pinned jar and trimmed Java runtime (mlp1)
#   make core-xylem       build the pinned FreeJ2ME-Plus libretro core (Xylem)
#   make runtime-xylem    build the pinned jar and trimmed Java runtime (Xylem)
#   make package-platform PLATFORM=mlp1|mlp1-xylem|rgdsplus-xylem
#   make package-mlp1     assemble build/package/J2ME.pak
#   make dist-pakrat      zip all platforms and print SHA-256 sums
#   make dist-source      GPL corresponding source for the core, the jar and the runtime
#   make validate         check pak.json against the content-pak contract
#   make smoke            run the packaged mlp1 core in an arm64 container (no device)
#   make smoke-xylem      run the packaged Xylem core in an arm64 container (no device)
#   make check            validate + package + validate packaged trees + smoke
#   make clean            remove build/ and dist/ outputs (keeps cached sources and downloads)
#   make distclean        remove build/ and dist/ entirely

SHELL := /bin/bash
REPO_ROOT := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))
PLATFORM ?= mlp1
BUILD ?= $(REPO_ROOT)/build
PACKAGE := $(BUILD)/package/J2ME.pak
DIST := $(BUILD)/dist
ROOT_DIST := $(REPO_ROOT)/dist
ARTIFACT := $(DIST)/J2ME.mlp1.pak.zip
XYLEM_IMAGE ?= ghcr.io/utility-muffin-research-kitchen/xylem-toolchain@sha256:060271ce8aa5d90043ed1b753da5c76e459d2fbd28628a4bfa96e0ae7eff40e7
XYLEM_BUILD := $(BUILD)/xylem
# Pak Rat refuses a content package without a floor, and with it the catalog.
XYLEM_MIN_LEAF := 1.0.0
XYLEM_PACKAGE_mlp1-xylem := $(BUILD)/mlp1-xylem/package/J2ME.pak
XYLEM_PACKAGE_rgdsplus-xylem := $(BUILD)/rgdsplus-xylem/package/J2ME.pak

# The contract this pak is validated against: content-paks-v1, its schema, and
# its reference validator, in the public leaf-contracts repository. CI pins
# the same SHA; a local clone is fine for development.
CONTRACT_REPO ?= https://github.com/Utility-Muffin-Research-Kitchen/leaf-contracts.git
CONTRACT_REF ?= b74130056342efdd6bdeb9ed7204968dd294fbde
CONTRACT_DIR ?= $(BUILD)/contract

.PHONY: all core verify-core runtime verify-runtime core-xylem verify-core-xylem runtime-xylem verify-runtime-xylem package-platform package-mlp1 package-mlp1-xylem package-rgdsplus-xylem dist-pakrat dist-source validate smoke smoke-xylem check check-xylem clean distclean help

all: dist-pakrat

help:
	@sed -n '1,21p' $(lastword $(MAKEFILE_LIST))

core:
	@"$(REPO_ROOT)/core/build-core.sh"

verify-core:
	@FORCE=1 "$(REPO_ROOT)/core/build-core.sh"

runtime:
	@"$(REPO_ROOT)/runtime/build-runtime.sh"

verify-runtime:
	@FORCE=1 "$(REPO_ROOT)/runtime/build-runtime.sh"

core-xylem:
	@CORE_LOCK="$(REPO_ROOT)/core/core.xylem.lock.json" \
		OUT_DIR="$(XYLEM_BUILD)/core" \
		IMAGE_REF="$(XYLEM_IMAGE)" \
		"$(REPO_ROOT)/core/build-core.sh"

verify-core-xylem:
	@FORCE=1 CORE_LOCK="$(REPO_ROOT)/core/core.xylem.lock.json" \
		OUT_DIR="$(XYLEM_BUILD)/core" \
		IMAGE_REF="$(XYLEM_IMAGE)" \
		"$(REPO_ROOT)/core/build-core.sh"

runtime-xylem:
	@RUNTIME_LOCK="$(REPO_ROOT)/runtime/runtime.xylem.lock.json" \
		CORE_LOCK="$(REPO_ROOT)/core/core.xylem.lock.json" \
		OUT_DIR="$(XYLEM_BUILD)/runtime" \
		WORK_DIR="$(XYLEM_BUILD)/runtime-work" \
		IMAGE_REF="$(XYLEM_IMAGE)" \
		"$(REPO_ROOT)/runtime/build-runtime.sh"

verify-runtime-xylem:
	@FORCE=1 RUNTIME_LOCK="$(REPO_ROOT)/runtime/runtime.xylem.lock.json" \
		CORE_LOCK="$(REPO_ROOT)/core/core.xylem.lock.json" \
		OUT_DIR="$(XYLEM_BUILD)/runtime" \
		WORK_DIR="$(XYLEM_BUILD)/runtime-work" \
		IMAGE_REF="$(XYLEM_IMAGE)" \
		"$(REPO_ROOT)/runtime/build-runtime.sh"

package-platform:
	@case "$(PLATFORM)" in \
		mlp1) $(MAKE) package-mlp1 ;; \
		mlp1-xylem) $(MAKE) package-mlp1-xylem ;; \
		rgdsplus-xylem) $(MAKE) package-rgdsplus-xylem ;; \
		*) echo "unsupported J2ME-pak platform: $(PLATFORM)" >&2; exit 1 ;; \
	esac

# The jar and the runtime sit beside the core because that is where the Leaf
# patch looks for them. Uninstalling the pak removes all three with it, and
# nothing goes into the shared BIOS folder.
package-mlp1: core runtime
	@rm -rf "$(PACKAGE)"
	@mkdir -p "$(PACKAGE)/cores" "$(PACKAGE)/info" "$(PACKAGE)/art"
	@cp "$(REPO_ROOT)/pak/pak.json" "$(PACKAGE)/pak.json"
	@cp "$(REPO_ROOT)/pak/art/J2ME.png" "$(PACKAGE)/art/J2ME.png"
	@cp "$(REPO_ROOT)/pak/art/J2ME-photo.png" "$(PACKAGE)/art/J2ME-photo.png"
	@cp "$(REPO_ROOT)/pak/art/J2ME-grid.png" "$(PACKAGE)/art/J2ME-grid.png"
	@cp "$(REPO_ROOT)/pak/art/GRID-ICON-SOURCE.md" "$(PACKAGE)/art/GRID-ICON-SOURCE.md"
	@cp "$(REPO_ROOT)/pak/art/J2ME-wordmark.png" "$(PACKAGE)/art/J2ME-wordmark.png"
	@cp "$(REPO_ROOT)/pak/art/WORDMARK-SOURCE.md" "$(PACKAGE)/art/WORDMARK-SOURCE.md"
	@cp "$(REPO_ROOT)/pak/art/LICENSE-ASSETS.md" "$(PACKAGE)/art/LICENSE-ASSETS.md"
	@cp "$(BUILD)/core/freej2me_plus_libretro.so" "$(PACKAGE)/cores/freej2me_plus_libretro.so"
	@cp "$(BUILD)/core/freej2me_plus_libretro.info" "$(PACKAGE)/info/freej2me_plus_libretro.info"
	@cp "$(BUILD)/runtime/freej2me_plus-lr.jar" "$(PACKAGE)/cores/freej2me_plus-lr.jar"
	@cp -Rp "$(BUILD)/runtime/jre" "$(PACKAGE)/cores/jre"
	@cp "$(REPO_ROOT)/LICENSES/CORE-LICENSE.txt" "$(PACKAGE)/LICENSE-CORE.txt"
	@cp "$(REPO_ROOT)/LICENSES/RUNTIME-LICENSE.txt" "$(PACKAGE)/LICENSE-RUNTIME.txt"
	@echo "packaged $(PACKAGE)"
	@echo "note: no launch.sh -- this is a pure content pak and is not listed in Apps."

define stage-xylem-package
	@rm -rf "$(XYLEM_PACKAGE_$(1))"
	@mkdir -p "$(XYLEM_PACKAGE_$(1))/cores" "$(XYLEM_PACKAGE_$(1))/info" "$(XYLEM_PACKAGE_$(1))/art"
	@python3 -c 'import json, pathlib, sys; m = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")); m["platform"] = sys.argv[2]; m["min_leaf_version"] = "$(XYLEM_MIN_LEAF)"; pathlib.Path(sys.argv[3]).write_text(json.dumps(m, indent=2) + "\n", encoding="utf-8")' \
		"$(REPO_ROOT)/pak/pak.json" "$(1)" "$(XYLEM_PACKAGE_$(1))/pak.json"
	@cp "$(REPO_ROOT)/pak/art/J2ME.png" "$(XYLEM_PACKAGE_$(1))/art/J2ME.png"
	@cp "$(REPO_ROOT)/pak/art/J2ME-photo.png" "$(XYLEM_PACKAGE_$(1))/art/J2ME-photo.png"
	@cp "$(REPO_ROOT)/pak/art/J2ME-grid.png" "$(XYLEM_PACKAGE_$(1))/art/J2ME-grid.png"
	@cp "$(REPO_ROOT)/pak/art/GRID-ICON-SOURCE.md" "$(XYLEM_PACKAGE_$(1))/art/GRID-ICON-SOURCE.md"
	@cp "$(REPO_ROOT)/pak/art/J2ME-wordmark.png" "$(XYLEM_PACKAGE_$(1))/art/J2ME-wordmark.png"
	@cp "$(REPO_ROOT)/pak/art/WORDMARK-SOURCE.md" "$(XYLEM_PACKAGE_$(1))/art/WORDMARK-SOURCE.md"
	@cp "$(REPO_ROOT)/pak/art/LICENSE-ASSETS.md" "$(XYLEM_PACKAGE_$(1))/art/LICENSE-ASSETS.md"
	@cp "$(XYLEM_BUILD)/core/freej2me_plus_libretro.so" "$(XYLEM_PACKAGE_$(1))/cores/freej2me_plus_libretro.so"
	@cp "$(XYLEM_BUILD)/core/freej2me_plus_libretro.info" "$(XYLEM_PACKAGE_$(1))/info/freej2me_plus_libretro.info"
	@cp "$(XYLEM_BUILD)/runtime/freej2me_plus-lr.jar" "$(XYLEM_PACKAGE_$(1))/cores/freej2me_plus-lr.jar"
	@cp -Rp "$(XYLEM_BUILD)/runtime/jre" "$(XYLEM_PACKAGE_$(1))/cores/jre"
	@cp "$(REPO_ROOT)/LICENSES/CORE-LICENSE.txt" "$(XYLEM_PACKAGE_$(1))/LICENSE-CORE.txt"
	@cp "$(REPO_ROOT)/LICENSES/RUNTIME-LICENSE.txt" "$(XYLEM_PACKAGE_$(1))/LICENSE-RUNTIME.txt"
	@echo "packaged $(XYLEM_PACKAGE_$(1))"
endef

package-mlp1-xylem: core-xylem runtime-xylem
	$(call stage-xylem-package,mlp1-xylem)

package-rgdsplus-xylem: core-xylem runtime-xylem
	$(call stage-xylem-package,rgdsplus-xylem)

dist-pakrat: package-mlp1 package-mlp1-xylem package-rgdsplus-xylem
	@mkdir -p "$(DIST)" "$(ROOT_DIST)"
	@rm -f "$(ARTIFACT)" "$(ROOT_DIST)/J2ME.mlp1.pak.zip" "$(ROOT_DIST)/J2ME.mlp1-xylem.pak.zip" "$(ROOT_DIST)/J2ME.rgdsplus-xylem.pak.zip"
	@cd "$(BUILD)/package" && zip -q -r -X "$(ARTIFACT)" "J2ME.pak"
	@cp "$(ARTIFACT)" "$(ROOT_DIST)/J2ME.mlp1.pak.zip"
	@cd "$(BUILD)/mlp1-xylem/package" && zip -q -r -X "$(ROOT_DIST)/J2ME.mlp1-xylem.pak.zip" "J2ME.pak"
	@cd "$(BUILD)/rgdsplus-xylem/package" && zip -q -r -X "$(ROOT_DIST)/J2ME.rgdsplus-xylem.pak.zip" "J2ME.pak"
	@python3 -c 'import hashlib, sys; [print("sha256", hashlib.sha256(open(p, "rb").read()).hexdigest(), p) for p in sys.argv[1:]]' \
		"$(ARTIFACT)" \
		"$(ROOT_DIST)/J2ME.mlp1-xylem.pak.zip" \
		"$(ROOT_DIST)/J2ME.rgdsplus-xylem.pak.zip"
	@echo "wrote $(ARTIFACT)"
	@echo "wrote $(ROOT_DIST)/J2ME.mlp1-xylem.pak.zip"
	@echo "wrote $(ROOT_DIST)/J2ME.rgdsplus-xylem.pak.zip"

# GPL corresponding source for every binary the pak ships: one archive for the
# core and the jar, built from the pinned FreeJ2ME-Plus commit, and Adoptium's
# own source tarball for the Java runtime. Publish both next to the artifact;
# a written offer is weaker than the source.
dist-source:
	@mkdir -p "$(DIST)"
	@SRC_DIR="$$("$(REPO_ROOT)/scripts/fetch-source.sh")" && \
	  python3 "$(REPO_ROOT)/scripts/make-source-archive.py" \
		--repo "$(REPO_ROOT)" \
		--source "$$SRC_DIR" \
		--output "$(DIST)/freej2me-plus-corresponding-source.tar.gz"
	@RUNTIME_SRC="$$("$(REPO_ROOT)/runtime/fetch-runtime-source.sh")" && \
	  cp "$$RUNTIME_SRC" "$(DIST)/$$(basename "$$RUNTIME_SRC")" && \
	  echo "wrote $(DIST)/$$(basename "$$RUNTIME_SRC") (sha256 checked against runtime.lock.json)"
	@cp "$(REPO_ROOT)/core/core.lock.json" "$(DIST)/core.lock.json"
	@cp "$(REPO_ROOT)/runtime/runtime.lock.json" "$(DIST)/runtime.lock.json"
	@cp "$(REPO_ROOT)/core/core.xylem.lock.json" "$(DIST)/core.xylem.lock.json"
	@cp "$(REPO_ROOT)/runtime/runtime.xylem.lock.json" "$(DIST)/runtime.xylem.lock.json"
	@python3 -c "import hashlib,sys;p=sys.argv[1];print('sha256', hashlib.sha256(open(p,'rb').read()).hexdigest())" \
		"$(DIST)/freej2me-plus-corresponding-source.tar.gz"
	@echo "wrote $(DIST)/freej2me-plus-corresponding-source.tar.gz"

$(CONTRACT_DIR):
	@mkdir -p "$(BUILD)"
	@echo "fetching contract $(CONTRACT_REF) from $(CONTRACT_REPO)"
	@(git init -q "$(CONTRACT_DIR)" && \
	  git -C "$(CONTRACT_DIR)" fetch -q --depth 1 "$(CONTRACT_REPO)" "$(CONTRACT_REF)" && \
	  git -C "$(CONTRACT_DIR)" checkout -q --detach FETCH_HEAD) \
		|| (rm -rf "$(CONTRACT_DIR)"; \
		    echo ""; \
		    echo "could not fetch the content-pak contract." >&2; \
		    echo "" >&2; \
		    echo "  It lives in the public leaf-contracts repository. If you have" >&2; \
		    echo "  a local clone, point at it:" >&2; \
		    echo "" >&2; \
		    echo "      make validate CONTRACT_DIR=/path/to/leaf-contracts" >&2; \
		    echo "" >&2; \
		    echo "  Otherwise check your network. Every other target in this" >&2; \
		    echo "  repository is self-contained and still works offline once" >&2; \
		    echo "  build/downloads holds the pinned archives." >&2; \
		    echo "" >&2; \
		    exit 1)

validate: | $(CONTRACT_DIR)
	@python3 "$(REPO_ROOT)/scripts/validate-pak.py" \
		--contract "$(CONTRACT_DIR)" --pak "$(REPO_ROOT)/pak"

smoke:
	@"$(REPO_ROOT)/tests/smoke-core.sh"

smoke-xylem:
	@SMOKE_PLATFORM=mlp1-xylem IMAGE_REF="$(XYLEM_IMAGE)" "$(REPO_ROOT)/tests/smoke-core.sh"

check-xylem: validate package-mlp1-xylem package-rgdsplus-xylem
	@python3 "$(REPO_ROOT)/scripts/validate-pak.py" \
		--contract "$(CONTRACT_DIR)" --pak "$(XYLEM_PACKAGE_mlp1-xylem)" --packaged --platform mlp1-xylem
	@python3 "$(REPO_ROOT)/scripts/validate-pak.py" \
		--contract "$(CONTRACT_DIR)" --pak "$(XYLEM_PACKAGE_rgdsplus-xylem)" --packaged --platform rgdsplus-xylem
	@$(MAKE) smoke-xylem

check: validate package-mlp1 package-mlp1-xylem package-rgdsplus-xylem
	@python3 "$(REPO_ROOT)/scripts/validate-pak.py" \
		--contract "$(CONTRACT_DIR)" --pak "$(PACKAGE)" --packaged --platform mlp1
	@python3 "$(REPO_ROOT)/scripts/validate-pak.py" \
		--contract "$(CONTRACT_DIR)" --pak "$(XYLEM_PACKAGE_mlp1-xylem)" --packaged --platform mlp1-xylem
	@python3 "$(REPO_ROOT)/scripts/validate-pak.py" \
		--contract "$(CONTRACT_DIR)" --pak "$(XYLEM_PACKAGE_rgdsplus-xylem)" --packaged --platform rgdsplus-xylem
	@"$(REPO_ROOT)/tests/smoke-core.sh"
	@$(MAKE) smoke-xylem

clean:
	@rm -rf "$(BUILD)/package" "$(BUILD)/mlp1-xylem" "$(BUILD)/rgdsplus-xylem" "$(BUILD)/dist" "$(ROOT_DIST)" "$(BUILD)/contract" "$(BUILD)/runtime-work" "$(XYLEM_BUILD)/runtime-work"

distclean:
	@rm -rf "$(BUILD)" "$(ROOT_DIST)"
