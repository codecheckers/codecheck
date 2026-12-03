#!/usr/bin/env sh
# Checks the AI Declaration Format file (aidecl.yaml, https://ai-declaration.org/) against its
# schema, warnings counting as errors. Needs the aidecl command on the PATH, in the version of
# tools/requirements-aidecl.txt (Python >= 3.12): CI installs it in
# .github/workflows/metadata.yaml; locally, install it in a virtualenv with
#   python3 -m venv .venv && .venv/bin/pip install -r tools/requirements-aidecl.txt
# and run PATH=.venv/bin:$PATH sh tools/check-aidecl.sh
set -eu
cd "$(dirname "$0")/.."
if ! command -v aidecl >/dev/null 2>&1; then
  echo "tools/check-aidecl.sh: aidecl not found, install it from tools/requirements-aidecl.txt" >&2
  exit 1
fi
aidecl --strict validate aidecl.yaml
