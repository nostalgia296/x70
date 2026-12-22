ZIG ?= zig
TARGET ?= aarch64-linux-musl
OPT ?= ReleaseSafe
OUT ?= zig-out/bin/x70-root
SRC := $(wildcard src/*.zig)
PROFILE ?=
SYMS ?=

all: $(OUT)

$(OUT): $(SRC)
	mkdir -p $(dir $(OUT))
	$(ZIG) build-exe src/main.zig -target $(TARGET) -lc -O $(OPT) -femit-bin=$(OUT)
	@for f in ksu.ko ksud; do if [ -f "$$f" ]; then cp "$$f" $(dir $(OUT)); fi; done

patch-test: $(OUT)
	@test -n "$(PROFILE)" || (echo "PROFILE=profiles/<target>.txt is required" >&2; exit 1)
	@test -n "$(SYMS)" || (echo "SYMS=syms/<symbols>.txt is required" >&2; exit 1)
	$(OUT) --profile "$(PROFILE)" --syms "$(SYMS)" --patch-only --patch-out zig-out/x70-patched.ko

clean:
	rm -f $(OUT)

.PHONY: all patch-test clean
