# Aether snapshots and recovery

Aether stores read-only snapshots of @ plus a separate EFI /boot archive in /.snapshots. The mounted @home, @log, @cache and @swap subvolumes are not snapshotted. This is not a backup against disk failure.

- Automatic daily snapshots: retain 7.
- Pre-pacman snapshots: retain 5, created before package installs, upgrades and removals; failure is reported but does not abort pacman.
- Manual snapshots: retained until manually removed: sudo aether-snapshot manual.
- List: sudo ls -lh /.snapshots
- Each snapshot contains root/, boot.tar and info. The archive is root-only and may contain boot secrets. Never upload it.

Recovery is intentionally manual and must be performed from a live USB, not the running root. First identify devices and verify the snapshot. Mount the Btrfs top level (subvolid=5) and EFI separately. For Aether only:

    mount -o subvolid=5 /dev/nvme0n1p2 /mnt
    mkdir -p /mnt-esp
    mount /dev/nvme0n1p1 /mnt-esp
    ls /mnt/@snapshots

Choose an exact snapshot directory with root and boot.tar. Back up the current EFI contents to separate storage and verify tar -tf on the snapshot archive. With no installed system subvolumes mounted, rename @ to a unique @failed-<timestamp> (never overwrite). Create a writable snapshot of the chosen root at /mnt/@. Restore the matching boot archive to the EFI partition after backing up and removing stale kernel/loader files; preserve any unrelated EFI bootloaders. Review loader entries and the root filesystem UUID. Remove a stale /mnt/@/var/lib/pacman/db.lck if it exists. Unmount and reboot. Keep the failed root until acceptance succeeds.

Do not attempt this on another layout without adapting device paths and checking fstab. Restore has not been physically tested. No automatic rollback or boot menu snapshot entries are provided.

## Recovery acceptance gate (disposable VM first)

Do not perform a destructive restore on a working laptop for the first test.
Use an expendable Arch VM with the same @, @snapshots, @home and FAT /boot
layout, and a separate hypervisor checkpoint. Record a known bootable kernel,
package inventory and a marker in /etc plus a different marker in home.

1. Create a manual snapshot and record its exact path. Verify the root is
   read-only, EFI archive is readable, and the marker exists in the snapshot.
2. Change the root marker and perform a normal full package upgrade. Keep
   the home marker as a control.
3. Boot the VM from live media and follow the manual procedure above.
   Verify device identities and preserve the failed root and current EFI
   backup. Do not apply example device paths blindly.
4. Boot the restored VM. Verify login, kernel/modules, package database,
   system services, network and desktop. Confirm the root marker reverted
   and the home marker did not.
5. Record hardware/VM type, source revision, snapshot ID, checks and
   PASS/FAIL. Keep the checkpoint until all checks pass.

This checklist is not proof of recovery. No real restore has been executed
as part of the reliability implementation. Aether Control configuration
rollback is separate from Btrfs/EFI recovery.
