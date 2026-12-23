# Symbol tables

Place kernel/module symbol tables here and pass the selected file at runtime.
The profile, symbol table, `.ko`, and kernel release must all belong to the
same target build:

```sh
./zig-out/bin/x70-root \
  --profile profiles/honor-x70-125.txt \
  --syms syms/syms-125.txt
```