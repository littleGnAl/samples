#!/usr/bin/env python3
import re
import sys
from zipfile import ZipFile

apk, abi = sys.argv[1:]
pattern = re.compile(rf"lib/{re.escape(abi)}/libapp\.so-\d+\.part\.so")
with ZipFile(apk) as archive:
    parts = [name for name in archive.namelist() if pattern.fullmatch(name)]
if not parts:
    raise SystemExit(f"No deferred .part.so for {abi} in {apk}")
print("\n".join(parts))
