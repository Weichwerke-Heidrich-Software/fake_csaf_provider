#!/bin/bash
#
# Creates all crypto files the server and its clients need: the test CA, the TLS certificate of the server, the client
# certificate "testclient" and the OpenPGP key pair. An existing valid CA and OpenPGP key pair are reused.
#
# Usage: create_crypto_files.sh [domain (default: localhost)] [output directory (default: crypto/ of this repository)]

set -e

domain="${1:-localhost}"
outdir=""
if [ -n "$2" ]; then
    # Resolved before changing the directory.
    outdir=$(realpath -m "$2")
fi

cd "$(dirname "$(realpath "$0")")/.."
outdir="${outdir:-$PWD/crypto}"

venv_py=$(./scripts/get_python_cmd.sh)

$venv_py -m fake_tls_certificate.main "$domain" --outdir "$outdir"
$venv_py -m fake_tls_certificate.main --client-cert testclient --outdir "$outdir"
$venv_py -m fake_openpgp_key.main --outdir "$outdir"
