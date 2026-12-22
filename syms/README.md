# Symbol tables

Place kernel/module symbol tables here and pass the selected file at runtime:

```sh
./zig-out/bin/x70-root \
  --profile profiles/honor-x70-125.txt \
  --syms syms/syms-125.txt
```

The patch parser expects `#variant <n>` sections and lines of
`<symbol_name> <link_address>`; only variant 0 entries are applied.
