#!/usr/bin/env bash

infect() {
	set -eu

	DOTS_DIR="$HOME/.dotfiles"

	if [ -d "$DOTS_DIR/.git" ]; then
		git -C "$DOTS_DIR" pull --ff-only
	else
		git clone https://github.com/luisnquin/jetson-config.git "$DOTS_DIR"
	fi

	cd "$DOTS_DIR" || exit 1
	nix --experimental-features "nix-command flakes" \
		run .#disko -- --mode disko --yes-wipe-all-disks ./disko-config.nix

	# disko creates the swap partition but never activates it, and the vendor
	# kernel's lto link steps peak near 3 GiB on a board with 8
	swapon /dev/disk/by-partlabel/disk-main-swap

	# the installer's /nix/store upper layer is a tmpfs, so build scratch would
	# otherwise be charged to ram
	mkdir -p /mnt/tmp
	export TMPDIR=/mnt/tmp

	if ! nixos-install --flake .#turing; then
		nixos-install --max-jobs 1 --flake .#turing
	fi
}

main() {
	sudo bash -c "$(declare -f infect); infect"
}

main
