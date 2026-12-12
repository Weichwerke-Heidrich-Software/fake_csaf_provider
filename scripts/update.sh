#!/bin/bash
# Upgrade all Python dependencies and refresh the Docker base image pin.
#
# Only Python releases uploaded at least MIN_PACKAGE_AGE_DAYS ago (default: 1) are considered,
# to reduce exposure to freshly published malicious releases (supply-chain attacks).

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

MIN_PACKAGE_AGE_DAYS="${MIN_PACKAGE_AGE_DAYS:-1}"

venv_py=$(./scripts/get_python_cmd.sh)

pip_supports_upload_cutoff() {
    "$venv_py" -m pip install --help 2>/dev/null | grep -q -- '--uploaded-prior-to'
}

$venv_py -m ensurepip --upgrade >/dev/null || true

if ! pip_supports_upload_cutoff; then
    # pip versions without --uploaded-prior-to silently ignore PIP_UPLOADED_PRIOR_TO,
    # so pip has to be upgraded once before the age restriction can be enforced.
    echo "pip does not support --uploaded-prior-to; upgrading pip first" >&2
    $venv_py -m pip install --quiet --upgrade pip
fi

if ! pip_supports_upload_cutoff; then
    echo "Error: pip does not support --uploaded-prior-to; refusing to update without age restriction" >&2
    exit 1
fi

# An absolute timestamp works with every pip version that knows the option (durations need pip >= 26.1).
# Set via the environment (not a CLI flag) so the restriction also applies to the pip self-upgrade
# and to pip subprocesses building isolated build environments.
PIP_UPLOADED_PRIOR_TO=$($venv_py -c "import datetime as d; print((d.datetime.now(d.timezone.utc) - d.timedelta(days=$MIN_PACKAGE_AGE_DAYS)).strftime('%Y-%m-%dT%H:%M:%SZ'))")
export PIP_UPLOADED_PRIOR_TO
echo "Only considering packages uploaded prior to $PIP_UPLOADED_PRIOR_TO" >&2

$venv_py -m pip install --quiet --upgrade pip
$venv_py -m pip install --quiet -r ./requirements.txt
$venv_py -m pip list --format=freeze \
    | cut -d= -f1 \
    | grep -v '^pip$' \
    | xargs -r $venv_py -m pip install --quiet --upgrade
$venv_py -m pip freeze > ./requirements.txt

# Pin the Docker base image to the current digest of the slim image matching the venv's Python version,
# so the container runs the interpreter the requirements were resolved with.
py_version=$($venv_py -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')
base_tag="${py_version}-slim"
base_digest=$(curl -fsSL "https://hub.docker.com/v2/repositories/library/python/tags/$base_tag" \
    | $venv_py -c 'import json, sys; print(json.load(sys.stdin)["digest"])')
if [[ ! "$base_digest" =~ ^sha256:[0-9a-f]{64}$ ]]; then
    echo "Error: could not determine digest of python:$base_tag" >&2
    exit 1
fi
sed -i -E "s|^FROM python:[^ ]+|FROM python:$base_tag@$base_digest|" ./Dockerfile
echo "Docker base image: python:$base_tag@$base_digest" >&2
