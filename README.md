# jetson-config

NixOS on a Jetson Orin Nano Super devkit, running JetPack 7 (L4T 39.2, kernel 6.8.12).

The installer ISO is cross-compiled from x86_64, so the Jetson never builds it.
The system itself installs to NVMe.

## Requirements

- Jetson Orin Nano devkit. The config is board-specific; for a non-Super board set
  `super = false` in `configuration.nix` and `installer/iso.nix`.
- An NVMe SSD in the M.2 slot. `disko-config.nix` wipes `/dev/nvme0n1` entirely.
- An x86_64 Linux machine with Nix and flakes.
- An SD card or USB stick, 2 GB or larger.
- Ethernet on the Jetson.

## Install

Build the ISO on x86_64:

```
nix build .#packages.x86_64-linux.installer-iso
```

Write it, then verify by reading it back — `dd` succeeding does not mean the card is
sound:

```
sudo dd if=result/iso/*.iso of=/dev/sdX bs=4M oflag=direct conv=fsync status=progress
sync
sudo sh -c 'head -c $(stat -c %s result/iso/*.iso) /dev/sdX' | sha256sum
sha256sum result/iso/*.iso
```

Boot the Jetson from it, then:

```
ssh nixos@nixos.local
infection
```

`infection` runs disko and `nixos-install`. Expect one to two hours: the vendor kernel
and the L4T out-of-tree modules build on the device, since the ISO's copies are
cross-compiled and hash differently.

The `infection` in `$PATH` is baked into the image, so a card written before a fix to
`installer/infection.sh` still runs the old script. Only `configuration.nix`,
`disko-config.nix` and `modules/` are cloned fresh at install time. To pick up a newer
script without rebuilding the ISO, run the clone instead:

```
sudo bash /root/.dotfiles/installer/infection.sh
```

Reboot and remove the boot medium, or leave it in and demote it in the UEFI boot order
— `efibootmgr -o` persists in QSPI:

```
efibootmgr           # find the entry whose PARTUUID is the NVMe ESP
sudo efibootmgr -o 0016,0017,0014,0001
```

## Access

sshd listens on 963; `services.endlessh` holds 22 as a tarpit. Password auth is off, so
the key in `configuration.nix` is the only way in over the network — the password is a
committed default and works at the physical console only.

The host is reachable as `turing` over Tailscale MagicDNS and as `turing.local` over mDNS.
Client side that is:

```
Host turing turing.local
  Port 963
  User luisnquin
```

## Notes

`overlays/nixpkgs.nix` skips the test suites of Python packages that do not pass
on 3.12 or need more memory than the board has. Without that the JetPack 7 UEFI firmware
does not build. The commits that added them say what each one is for; check them when
bumping the flake.

The firmware in QSPI and the kernel must share a major JetPack version. If a card does
not boot, the firmware predates it:

```
nix build .#packages.x86_64-linux.flash-firmware
```

Hold FC REC, apply power with USB-C connected to the host, release after two seconds,
confirm `0955:7523` in `lsusb`, then run `result/bin/initrd-flash-*`. Recovery mode is a
SoC ROM path and does not depend on valid firmware, so an interrupted flash is
retryable.

There is no Linux console on HDMI or DP — `/dev/console` is `ttyTCU0`. UEFI does render
there, but once the kernel takes over the only ways in are SSH, the Type-C port
(`jetson.usbDeviceMode.enable`), or a UART adapter.

`cudaSupport` costs nothing here because nothing in the closure consumes CUDA. The first
package that does will build on the device, uncached.
