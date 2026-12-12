# Router lab preparation

[Back to README](../README.md)

Aether's first router lab will use an isolated wired connection to the target, keeping normal Internet and SSH on Wi-Fi. Connect a dedicated Ethernet adapter directly to the target, not to the production switch. No DHCP server, TFTP service, network bridge or forwarding is enabled by this repository.

## Inventory (read-only)

```bash
bash scripts/check-workstation.sh
ip -br link
ip -4 route
nmcli device status
lsusb
```

Identify the wired adapter by unplugging/replugging it and comparing the interface list. Before configuring a lab connection, verify its exact device, the target router's model and revision, bootloader/recovery method and required boot subnet. Avoid any subnet overlapping the normal LAN. If the required boot subnet overlaps, use a dedicated network namespace or disconnect the normal network; do not override the Wi-Fi default route.

Later we will create a non-autoconnecting wired profile or namespace, bind DHCP/TFTP only to that interface and verify the actual listening sockets and packet captures. Do not start a system-wide dnsmasq service. Boot image and exact netboot instructions are target-specific and not included yet.

## Physical power and snapshot acceptance

Run the workstation report on AC, unplug and run it again after at least 20 seconds, then reconnect and repeat. Check the power profile and brightness transition, and test recognized USB-C power separately if the laptop supports charging from it. Save all work before waiting for a ten-minute battery idle suspend; confirm that a powered laptop stays awake and that battery suspend resumes correctly. A short physical test is not a battery-runtime benchmark.

Run `sudo aether-snapshot manual` only when no package transaction is running. Run the report again to verify read-only snapshot and readable EFI archive. This is not a restoration test. Perform restore testing on a spare disk or snapshot-enabled test VM with the matching filesystem layout before relying on recovery.
