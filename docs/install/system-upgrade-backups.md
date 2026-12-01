# Pre-upgrade system backups

The **System Upgrade** launcher supports two pre-upgrade providers. It uses a configured Snapper `root` snapshot when available. Otherwise, it uses Timeshift in RSYNC mode when Timeshift, `jq`, and `rsync` are installed and its configured backup filesystem is mounted. If both are configured, Timeshift is attempted if Snapper cannot create a verified snapshot.

The final Pacman transaction summary and confirmation remain authoritative. If neither provider is usable, the launcher asks for explicit confirmation before running the update without a snapshot or backup. If snapshot creation fails, it asks the same question.

## Snapper system

Install and configure Snapper for the root filesystem using the system's existing Btrfs layout. The launcher checks for a Snapper configuration named `root` and creates a single snapshot with the description `Before full system upgrade`. Snapper root snapshots do not include separately mounted subvolumes such as `/home` or `/var`.

## Timeshift system

Install the official Arch packages:

```bash
sudo pacman -S --needed timeshift jq rsync
```

Open Timeshift settings, select **RSYNC** mode, and choose a mounted Linux filesystem for its snapshot location. Keep the backup filesystem mounted at the same path before starting a system upgrade. The launcher reads Timeshift's `/etc/timeshift/timeshift.json` configuration and requires a configured backup device mounted somewhere other than `/`; paths containing spaces are not supported by the snapshot verification step.

Before Pacman runs, the launcher creates an on-demand Timeshift restore point. It verifies the snapshot metadata, checks that the snapshot contains `/var/lib/pacman/local`, and compares the saved `/boot` contents with the live boot files. If the check fails, it does not claim the backup succeeded and asks whether to proceed without one.

Use Timeshift's restore flow to recover a selected restore point. When restoring from a live environment, identify the original root, boot, and backup filesystems carefully and review Timeshift's destination mapping before confirming.

[Timeshift upstream documentation](https://github.com/linuxmint/timeshift#system-restore) · [Arch Timeshift command reference](https://man.archlinux.org/man/extra/timeshift/timeshift.1.en)
