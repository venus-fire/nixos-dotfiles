# -----------------------------------------------------------------------------
# modules/fingerprint.nix — Synaptics 06cb:00be fingerprint reader
# -----------------------------------------------------------------------------
# The Yoga C940-14IIL ships a Synaptics "Tudor"/Prometheus sensor (USB ID
# 06cb:00be, vendor-specific class ff).  It is a MATCH-IN-SENSOR design: the
# matching runs inside the sensor's own firmware, behind an encrypted channel
# whose protocol Synaptics never documented.  That is why there is no kernel
# driver for it and why upstream libfprint marks this exact ID "Won't Fix" —
# a host-side driver cannot be written against a published spec.
#
# synaTudor (Popax21/synaTudor) solves it a different way: it runtime-relinks
# Lenovo's proprietary Windows driver and runs its matching code on Linux,
# exposed to fprintd as a libfprint TOD (Touch OEM Driver) module.  The
# 'synatudor' flake input packages that as a NixOS module; this file enables it.
#
# CAVEATS:
#   - Unfree: bundles a proprietary Windows binary (allowUnfree is already set
#     globally in modules/nix-settings.nix).
#   - Upstream warns this can brick the sensor or corrupt its firmware.
#   - Needs a REBOOT after the first activation — the daemon's sandbox, its
#     udev uaccess tag and the D-Bus service are only reliable from a fresh
#     boot (hence `nixos-rebuild boot`, not `switch`).
#
# Usage:
#   fprintd-enroll      # enroll a finger (touch repeatedly when prompted)
#   fprintd-verify      # test a match
#   fprintd-list venus  # list enrolled prints
# Logs:      journalctl -b -u tudor-host-launcher -u fprintd
# State:     /var/lib/tudor   (pairing + enrollment data)
{ inputs, ... }:
{
  imports = [ inputs.synatudor.nixosModules.default ];

  services.synaptics-tudor-fingerprint = {
    enable = true;

    # The module defaults to Lenovo's ThinkPad package (r19fp02w.exe) as the
    # Windows driver to relink.  That is the same Synaptics WBDI driver family
    # this sensor uses, so it is the right default here too.  If pairing fails,
    # substitute the Yoga C940 package (Lenovo download DS541208) by dropping
    # the .exe next to the other machine-local files and uncommenting:
    #
    #   firmware = /etc/nixos/ds541208.exe;
  };
}
