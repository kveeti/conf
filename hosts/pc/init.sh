#!/usr/bin/env bash

# First-install bootstrap for pc. Mirrors atx/worker: stage the initrd-unlock
# SSH key and the age key, then nixos-anywhere. Generate ./keys/ right before
# running this and delete them after (never persisted):
#   ssh-keygen -t mldsa44-ed25519 -N "" -f ./keys/unlocking_ssh_host_mldsa44_ed25519_key
#   age-keygen -pq -o ./keys/host-pq.key

TARGET_HOST=${1:-}
if [[ -z "$TARGET_HOST" ]]; then
	echo "usage: $0 <target_host>"
	exit 1
fi

flake_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

temp=$(mktemp -d)

cleanup() {
  rm -rf "$temp"
}
trap cleanup EXIT

install -d -m755 "$temp/etc/secrets/initrd"
install -m600 ./keys/unlocking_ssh_host_mldsa44_ed25519_key \
	"$temp/etc/secrets/initrd/ssh_host_mldsa44_ed25519_key"

install -d -m700 "$temp/etc/age"
install -m400 ./keys/host-pq.key "$temp/etc/age/host-pq.key"

nix --extra-experimental-features "nix-command flakes" run \
	github:nix-community/nixos-anywhere -- \
	--extra-files "$temp" \
	--generate-hardware-config nixos-generate-config "$flake_root/hosts/pc/hardware-config.nix" \
	--flake "path:$flake_root#pc" \
	--build-on remote \
	--target-host nixos@$TARGET_HOST --ssh-port 22
