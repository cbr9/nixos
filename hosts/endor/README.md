# Endor: wake-on-LAN relay

Endor is a Raspberry Pi 4 with a persistent USB installation. It joins Mandalore
over Wi-Fi and sends wake packets to naboo through the home LAN. It has no Home
Manager development environment, application hosting, external data drive, or
Restic jobs.

The Pi profile's downstream kernel is overridden with `pkgs.linuxPackages`.
At the current lock, Linux 6.18.66 and its ARM64 modules are available from
`cache.nixos.org`, avoiding kernel compilation under emulation. Recheck cache
availability after updating the lock. USB boot, Wi-Fi, and GPIO still need
verification on the actual Pi.

## Prepare and boot

On naboo, temporarily stop `devmon` before flashing:

```sh
systemctl --user stop devmon.service
```

Its explicit `udisksctl mount` calls can ignore `UDISKS_IGNORE=1` and mount
partitions read-write as soon as the image write finishes. This changes
filesystem metadata and invalidates a byte-for-byte comparison, even if the
write succeeded. Keep it stopped through image verification, Wi-Fi provisioning,
and unplugging the USB. Then restore automatic mounting with
`systemctl --user start devmon.service`. Do not skip comparison failures.

1. Build on naboo (aarch64 emulation must be enabled):

   ```sh
   nix build .#nixosConfigurations.endor.config.system.build.sdImage --out-link result-endor
   ```

2. Identify the USB drive again by **model, size, and serial**. Unmount its
   partitions, then write the image under `result-endor/sd-image/` to the **whole
   USB device**, not a partition. This destroys all existing contents. Do not
   reuse a `/dev/sdX` name from a previous session without checking it.
3. Mount the USB's ext4 root partition. Create `/var/lib/endor` there with mode
   `0700`, owned by root, and provision `wifi.env` with mode `0600`, owned by root.
   The existing decrypted `wifi/password` secret on naboo is already in the
   required environment-file format (`password=...`); copy it directly without
   printing its contents, and append `iot_ssid=<iot-wifi-ssid>` for the primary
   IoT Wi-Fi profile. Never put this file in the repository or Nix store.
4. Unmount cleanly, insert the USB in the Pi, and power it on. The Pi's EEPROM
   must already support and enable USB boot; otherwise it needs a separate
   bootloader update. Remove other boot media to avoid booting the wrong system.
5. Find Endor's DHCP address in the FRITZ!Box. Connect from naboo using its
   existing Dev Key:

   ```sh
   ssh root@<endor-lan-address>
   ```

   If the key is not offered by the SSH agent, pass `-i` with the local private
   key path. Do not copy the private key to Endor.
6. On Endor, run `tailscale up` and open its authentication link to enroll it in
   the existing tailnet. The shared Tailscale module enables Tailscale SSH;
   ensure the tailnet SSH policy permits your identity to log in as `cabero`.

The image contains the public administration key, but **no** Wi-Fi password,
private SSH key, or Tailscale enrollment token. Keep the provisioned USB secure:
its Wi-Fi credential and, after enrollment, Tailscale identity are not encrypted
at rest.

## Wake naboo from the phone

Connect the phone to Tailscale and use an SSH app:

```sh
ssh cabero@endor
wake-naboo
```

Use Endor's Tailscale IP if MagicDNS is unavailable. The command sends UDP port 9
to `192.168.0.255` for MAC `2c:f0:5d:74:c9:5f`; update the address if the home
subnet changes. It does not need sudo. Output reports a wake-packet attempt,
**not proof that naboo started**. Check naboo's actual reachability afterward.

No router port forwarding is required. Endor must stay powered on, and the Wi-Fi
network/extender must forward LAN broadcasts. Test from mobile data while naboo
is suspended before relying on remote wake.

Wake from shutdown additionally depends on naboo's firmware and Ethernet power
settings. Its currently enabled WoL setting is temporary until made persistent.

## Administration and logs

Regular OpenSSH accepts the Dev Key for `root` and `cabero`, with password and
keyboard-interactive authentication disabled. Root key access supports initial
setup and deploy-rs without passwordless sudo. Tailscale SSH access is separately
controlled by the tailnet policy.

Useful commands on Endor:

```sh
journalctl -b -u NetworkManager -u NetworkManager-ensure-profiles
journalctl -b -u tailscaled
journalctl -b -u fan-control
journalctl -b -u prometheus -u grafana
```

## Thermal & Fan Monitoring

`fan-control` exposes Prometheus metrics on `127.0.0.1:9105/metrics`, scraped every 1s by a local Prometheus instance (30d / 256MB retention) and visualized in Grafana at `http://endor:3000` (reachable over Tailscale, anonymous read-only viewer enabled).

Journals are size-limited for the small USB drive. Future deploy-rs updates use
root SSH authentication. Retain the provisioned Wi-Fi file across updates.
