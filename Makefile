# BC-250 optimization guide - helper targets.
PREFIX_TOOLS ?= $(HOME)/bc250-tools
SHELLCHECK   ?= shellcheck

.PHONY: help build test lint install-tools clean

help:
	@echo "make build          compile cutest (needs gcc + OpenCL headers/ICD)"
	@echo "make test           run the offline test suite (no hardware needed)"
	@echo "make lint           shellcheck every script (needs shellcheck)"
	@echo "make install-tools  copy scripts + cutest to $(PREFIX_TOOLS)"

build: scripts/cutest

scripts/cutest: src/cutest.c
	gcc -O2 -Wall -Wextra -o $@ $< -lOpenCL -lm -pthread

test:
	bash tests/run.sh

lint:
	$(SHELLCHECK) -x -S warning scripts/*.sh tests/run.sh

install-tools: build
	mkdir -p $(PREFIX_TOOLS)
	cp scripts/*.sh scripts/cutest $(PREFIX_TOOLS)/
	chmod +x $(PREFIX_TOOLS)/*

clean:
	rm -f scripts/cutest
