#!/bin/sh
# same.sh PROGRAM FOLDER: the stored cases are those that the oracle writes.
"$1" >"$2/Cases.ob" && cmp "$2/Cases.ob" tests/core/src/Cases.ob && cmp "$2/Cases.ob" tests/document/src/Cases.ob
