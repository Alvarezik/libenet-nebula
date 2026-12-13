#!/usr/bin/env bash
set -euo pipefail

# Source ZIPs cannot store Git submodule gitlinks. Fetch an immutable revision
# explicitly so the same Android native animation code is used for every build.
RLOTTIE_REPO="https://github.com/Samsung/rlottie.git"
RLOTTIE_REF="f487eff2f8086b84ae1c7faa0418abec909e874b"
BASE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="${BASE}/third_party/rlottie"

if [[ -f "${DEST}/src/CMakeLists.txt" ]]; then
  if [[ ! -e "${DEST}/.git" ]]; then
    echo "Existing rlottie source is not a verifiable git checkout" >&2
    exit 1
  fi
  actual="$(git -C "${DEST}" rev-parse HEAD)"
  if [[ "${actual}" != "${RLOTTIE_REF}" ]]; then
    echo "rlottie tree at ${actual}, expected ${RLOTTIE_REF}" >&2
    exit 1
  fi
  exit 0
fi

if [[ -d "${DEST}" ]]; then
  if [[ -n "$(find "${DEST}" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
    echo "Non-empty unverified rlottie directory: ${DEST}" >&2
    exit 1
  fi
  rmdir "${DEST}"
fi

git clone --no-checkout --filter=blob:none "${RLOTTIE_REPO}" "${DEST}"
git -C "${DEST}" checkout --detach "${RLOTTIE_REF}"
actual="$(git -C "${DEST}" rev-parse HEAD)"
[[ "${actual}" == "${RLOTTIE_REF}" ]] || {
  echo "rlottie pin verification failed" >&2
  exit 1
}
test -f "${DEST}/src/CMakeLists.txt"
echo "rlottie pinned at ${actual}"
