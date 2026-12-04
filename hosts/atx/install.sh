#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 3 ]]; then
  echo "usage: $0 <target-host> <initrd-ssh-host-key> <age-key>" >&2
  exit 2
fi

target_host=$1
initrd_ssh_host_key=$2
age_key=$3
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
flake_root=$(cd -- "$script_dir/../.." && pwd)
temporary_files=$(mktemp -d)

cleanup() {
  rm -rf "$temporary_files"
}
trap cleanup EXIT

if ! ssh-keygen -y -f "$initrd_ssh_host_key" | grep -q '^ssh-mldsa44-ed25519 '; then
  echo "invalid ML-DSA SSH private key: $initrd_ssh_host_key" >&2
  exit 1
fi

if ! grep -q '^AGE-SECRET-KEY-PQ-' "$age_key"; then
  echo "invalid post-quantum age key: $age_key" >&2
  exit 1
fi

install -d -m755 "$temporary_files/etc/secrets/initrd"
install -m600 "$initrd_ssh_host_key" \
  "$temporary_files/etc/secrets/initrd/ssh_host_mldsa44_ed25519_key"
install -d -m700 "$temporary_files/etc/age"
install -m400 "$age_key" "$temporary_files/etc/age/host-pq.key"

nix run github:nix-community/nixos-anywhere -- \
  --extra-files "$temporary_files" \
  --flake "path:$flake_root#atx" \
  --build-on remote \
  --target-host "nixos@$target_host" \
  --ssh-port 22
