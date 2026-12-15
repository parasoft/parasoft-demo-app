#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 3 || $2 != *.json ]]; then
  echo "Usage: bash $0 <java-sbom.json> <release-sbom.json> <shared-sbom_process.sh>" >&2
  exit 1
fi

frontend=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
java_sbom=$(realpath -- "$1")
release_sbom=$(realpath -m -- "$2")
processor=$(realpath -- "$3")
if [[ ! -f "$java_sbom" || ! -f "$processor" || "$java_sbom" == "$release_sbom" ]]; then
  echo "Provide an existing Java SBOM and shared processor, and a separate release SBOM path." >&2
  exit 1
fi

scratch=$(mktemp -d "$(dirname -- "$release_sbom")/.pda-sbom.XXXXXXXX")
cleanup() {
  rm -f -- "$scratch/frontend.json" "$scratch/merged.json" "$scratch/merged.json.tmp"
  rmdir -- "$scratch" 2>/dev/null || true
}
trap cleanup EXIT

tool_path() {
  # Jenkins can run Bash under Cygwin while Node and Maven use Windows paths.
  if command -v cygpath >/dev/null 2>&1; then
    cygpath -am -- "$1"
  else
    printf '%s\n' "$1"
  fi
}

frontend_sbom=$(tool_path "$scratch/frontend.json")
merged_sbom=$(tool_path "$scratch/merged.json")
(
  cd -- "$frontend"
  npm ci --ignore-scripts
  npm run sbom -- --output-file "$frontend_sbom"
)

# The shared processor uploads by default. Validate the actual merged result first.
PROJECT_NAME="${PROJECT_NAME:-Parasoft Demo Application}" SBOM_FILENAME="${merged_sbom%.json}" \
  UPLOAD_TO_DTRACK=false GENERATE_WIKI=false \
  bash "$processor" "$(tool_path "$java_sbom")" "$frontend_sbom"

node "$(tool_path "$frontend/scripts/check-angular-sbom.js")" "$merged_sbom"
mv -f -- "$scratch/merged.json" "$release_sbom"
printf 'Verified release SBOM: %s\n' "$release_sbom"
