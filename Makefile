ZIG ?= zig
TARGET ?= aarch64-linux-musl
OPT ?= ReleaseSafe
OUT ?= zig-out/bin/x70-root
SRC := $(wildcard src/*.zig)

all: $(OUT)

$(OUT): $(SRC)
	mkdir -p $(dir $(OUT))
	$(ZIG) build-exe src/main.zig -target $(TARGET) -lc -O $(OPT) -femit-bin=$(OUT)
	@for f in profile syms ksu.ko ksud; do if [ -f "$$f" ]; then cp "$$f" $(dir $(OUT)); fi; done

patch-test: $(OUT)
	$(OUT) --patch-only --patch-out zig-out/x70-patched.ko

clean:
	rm -f $(OUT)

.PHONY: all patch-test clean
