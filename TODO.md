# TODO

Open work, roughly in order. Pick one and say so in `dev-talk`.

## Getting to the installer
- [ ] **WindowServer on real hardware.** The current blocker: launchd's `posix_spawn` of WindowServer fails with errno 2 (`ENOENT`). Suspected cause: the macOS 27 kernel running with a userspace from a different build. Not confirmed. In QEMU WindowServer now starts and stays up; those fixes have not been tried on the real PC.
- [ ] **Real Sandbox policy.** A stand-in Sandbox policy in the loader now keeps launchd's service lookups working. Loading Apple's Sandbox kext still panics ("shenanigans", `evaluate.c`): it needs the platform sandbox profile.
- [ ] **Trusted services.** launchd rejects plists with `_Conclave` (for example WindowServer) because there is no trust cache. We strip the key for now; a proper trust-cache story is better.
- [ ] **Power management.** `pmset`/powerd have nothing to talk to, so the recovery system reboots. We stub `pmset` for now.
- [x] **Graphics.** The kext collection now includes the graphics kexts it was missing (IONDRVSupport added), and Apple's generic framebuffer driver lets WindowServer draw in QEMU. Next is the NVIDIA driver (built on NullMoth's macOS 27 driver) for real hardware.
- [x] **Kext daemon and LiveFS.** The loader no longer holds the IOKit registry root busy while waiting for the kext daemon, and the LiveFS kext (lifs) is added to the collection and loaded at boot. work_interval_ctl can now create work intervals without the PRIV_WORK_INTERVAL grant.
- [ ] **USB keyboard and mouse** (HID) in the recovery environment. In QEMU, recovery is waiting on this at its setup screen.
- [ ] **Installer app** launching on top of the above.

## Platform
- [ ] **AMD multi-core.** In QEMU the kernel divides by zero while sizing the CPU topology on the EPYC model. The AMD patches avoid it by reporting one core and one thread (`cpus=1`, MSR 0x35 and two topology patches), so real Ryzen runs on one core too. See `docs/notes/amd-patches-review-ee87577.md`.
- [ ] **Real hardware.** First tests on an AMD Ryzen PC: the kernel and launchd boot, WindowServer doesn't (see above). More boards, NVMe and USB wanted, with notes in `hardware-support`.
- [ ] **AMFI.** The AMFI stand-in returns 0 everywhere; a more faithful stub or the real thing would help.
- [ ] **NVRAM and EFI runtime.** Proper runtime services instead of the stub table.
- [ ] **Wi-Fi, audio, Bluetooth.** Not started.

## Tooling
- [x] Rust port of `tools/kcbuild.py` (`crates/anathema-kc`).
- [x] An installer/setup tool (`crates/anathema-setup`) that downloads KDKs, links `xkc.bin`, and writes the `anathema-xboot` ESP on Windows (full root/payload image staging stays in `tools/`).
- [x] Unit tests for the `anathema-xboot` loader (`crates/anathema-xboot`).
- [ ] Faster test loop: parallel emulator runs, disk snapshots.
