#!/usr/bin/env bash
set -e

# tool/verify.sh
#
# Unified verification entry point for POSIX environments.
# Delegates directly to tool/verify.dart.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

cd "$REPO_ROOT"
exec dart run tool/verify.dart "$@"
