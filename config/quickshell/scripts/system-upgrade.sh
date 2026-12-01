#!/usr/bin/env bash
set -uo pipefail

# Pacman remains the transaction authority. This launcher previews with Pacman's
# non-committing print mode, then leaves the final transaction summary and
# confirmation to a normal `pacman -Syu` invocation.

action=${1:-}
script_path=$(readlink -f -- "${BASH_SOURCE[0]}")
export PATH="$HOME/.local/bin:$HOME/.npm-global/bin:$HOME/.local/share/mise/shims:$PATH"
preflight_tmp_dir=""

cleanup_preflight() {
  if [[ -n "$preflight_tmp_dir" && -d "$preflight_tmp_dir" ]]; then
    rm -rf -- "$preflight_tmp_dir"
  fi
}

open_terminal() {
  local terminal=${KMDOT_LAUNCHER_TERMINAL:-ghostty}
  command -v "$terminal" >/dev/null 2>&1 || {
    printf 'Terminal not found: %s\n' "$terminal" >&2
    return 1
  }
  setsid nohup "$terminal" -e bash -lc '"$1" run; status=$?; printf "\\nSystem-upgrade flow finished with status %s. Press Enter to close this window. " "$status"; read -r _; exit "$status"' kmdot-system-upgrade "$script_path" </dev/null >/dev/null 2>&1 &
  printf 'Opened the system-upgrade preflight in %s.\n' "$terminal"
}

human_kib() {
  awk -v kib="$1" 'BEGIN {
    value = kib * 1024
    split("B KiB MiB GiB TiB", units, " ")
    unit = 1
    while (value >= 1024 && unit < 5) { value /= 1024; unit++ }
    printf "%.1f %s", value, units[unit]
  }'
}

plan_summary() {
  local installed_file=$1 targets_file=$2 root_space=$3 boot_space=$4 efi_space=$5 pending_configs=$6
  awk -F'|' -v root_space="$root_space" -v boot_space="$boot_space" -v efi_space="$efi_space" -v pending_configs="$pending_configs" '
    FNR == NR { installed[$1] = $2; next }
    NF >= 4 && $1 ~ /^[[:alnum:]@._+-]+$/ && $2 != "" {
      count++
      base = $4 == "" ? $1 : $4
      bases[base] = 1
      if (!($1 in installed)) new_targets++
      else if (installed[$1] != $2) version_changes++
      if ($1 ~ /^linux(-|$)/) kernel = 1
      if ($1 ~ /^(lib32-)?(mesa($|-)|vulkan-|nvidia|amdvlk|libdrm|xf86-video-)/) graphics = 1
      if ($1 ~ /^(glibc|systemd(-|$)|pacman|grub(-|$)|mkinitcpio(-|$)|dracut(-|$)|openssl(-|$)|cryptsetup(-|$)|sudo)$/) core = 1
      if ($1 ~ /^(hyprland|quickshell|qt[56]-|kwin|plasma-)/) desktop = 1
    }
    END {
      for (base in bases) base_count++
      printf "Local report: %d Pacman targets across %d package bases", count, base_count
      if (version_changes > 0) printf "; %d installed versions change", version_changes
      if (new_targets > 0) printf "; %d targets are new package names", new_targets
      details = ""
      if (kernel) details = details (details == "" ? "" : ", ") "kernel"
      if (graphics) details = details (details == "" ? "" : ", ") "graphics stack"
      if (core) details = details (details == "" ? "" : ", ") "core system"
      if (desktop) details = details (details == "" ? "" : ", ") "desktop stack"
      if (details != "") printf "; includes %s updates", details
      if (root_space != "") printf "; / has %s free", root_space
      if (boot_space != "") printf "; /boot has %s free", boot_space
      if (efi_space != "") printf "; EFI partition has %s free", efi_space
      if (pending_configs > 0) printf "; %d pre-existing .pacnew/.pacsave files", pending_configs
      printf "."
    }
  ' "$installed_file" "$targets_file"
}

TIMESHIFT_DEVICE_UUID=""
TIMESHIFT_BACKUP_MOUNT=""

timeshift_is_configured() {
  local config=/etc/timeshift/timeshift.json device_uuid backup_mount

  command -v timeshift >/dev/null 2>&1 || return 1
  command -v jq >/dev/null 2>&1 || return 1
  command -v rsync >/dev/null 2>&1 || return 1
  [[ -f "$config" ]] || return 1

  device_uuid=$(sudo jq -er '.backup_device_uuid | strings | select(test("^[0-9a-fA-F-]+$"))' "$config" 2>/dev/null) || return 1
  backup_mount=$(findmnt -rn --first-only --source "UUID=$device_uuid" --output TARGET 2>/dev/null) || return 1
  [[ -n "$backup_mount" && "$backup_mount" != / && "$backup_mount" != *\\x* ]] || return 1

  TIMESHIFT_DEVICE_UUID=$device_uuid
  TIMESHIFT_BACKUP_MOUNT=$backup_mount
}

create_timeshift_snapshot() {
  local comment snapshot_name snapshot_dir boot_mount boot_changes
  local log_file="$preflight_tmp_dir/timeshift"

  if ! timeshift_is_configured; then
    printf 'Timeshift is not configured with a mounted backup filesystem.\n'
    return 1
  fi

  for boot_mount in /boot /boot/efi; do
    if findmnt --fstab --mountpoint "$boot_mount" >/dev/null 2>&1 &&
      ! findmnt --mountpoint "$boot_mount" >/dev/null 2>&1; then
      printf 'Mount %s before creating the Timeshift restore point.\n' "$boot_mount"
      return 1
    fi
  done

  comment="Before full system upgrade (${preflight_tmp_dir##*/}-$(date +%s%N))"
  if ! sudo env LC_ALL=C timeshift --create --rsync --scripted --quiet \
    --snapshot-device "$TIMESHIFT_DEVICE_UUID" --comments "$comment" 2>&1 | tee "$log_file"; then
    return 1
  fi

  snapshot_name=$(sed -nE "s/^Tagged snapshot '([0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2})':.*$/\1/p" "$log_file")
  [[ "$snapshot_name" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2}$ ]] || return 1
  snapshot_dir="$TIMESHIFT_BACKUP_MOUNT/timeshift/snapshots/$snapshot_name"
  sudo jq -e --arg comment "$comment" '.type == "rsync" and .comments == $comment' "$snapshot_dir/info.json" >/dev/null || return 1
  sudo test -d "$snapshot_dir/localhost/var/lib/pacman/local" || return 1

  if ! boot_changes=$(sudo rsync --recursive --links --checksum --dry-run --delete --itemize-changes \
    /boot/ "$snapshot_dir/localhost/boot/") || [[ -n "$boot_changes" ]]; then
    printf 'The saved boot files could not be verified.\n%s\n' "$boot_changes"
    return 1
  fi
  printf 'Created Timeshift restore point %s and verified /boot.\n' "$snapshot_name"
}

confirm_without_backup() {
  local answer

  while true; do
    read -r -p 'Proceed with the system update without a snapshot or backup? [y/N] ' answer || return 1
    case "${answer,,}" in
      y|yes)
        printf 'Continuing without a snapshot or backup, as requested.\n'
        return 0
        ;;
      ''|n|no|e|exit)
        printf 'Exited. No packages were changed.\n'
        return 1
        ;;
      *) printf 'Enter Y to proceed without a backup, or N to exit.\n' ;;
    esac
  done
}

run_preflight() {
  local preview_file dbcheck_file installed_file targets_file disk_file preview_status db_status target_count known_notice_errors
  local root_kib boot_kib efi_kib root_space boot_space efi_space pending_configs summary snapshot_choice proceed_choice snapshot_id
  local has_snapper has_timeshift snapshot_provider snapshot_created
  preflight_tmp_dir=$(mktemp -d)
  preview_file="$preflight_tmp_dir/pacman-preview"
  dbcheck_file="$preflight_tmp_dir/pacman-db-check"
  installed_file="$preflight_tmp_dir/installed-packages"
  targets_file="$preflight_tmp_dir/upgrade-targets"
  disk_file="$preflight_tmp_dir/disk-space"
  trap cleanup_preflight EXIT

  if ! command -v pacman >/dev/null 2>&1 || ! command -v sudo >/dev/null 2>&1; then
    printf 'Preflight failed: Pacman or sudo is unavailable. No packages were changed.\n'
    return 1
  fi

  printf 'Refreshing official repositories and asking Pacman for an upgrade preview…\n'
  sudo pacman --color never -Syu --print --print-format '%n|%v|%r|%e' 2>&1 \
    | tee "$preview_file" \
    | awk -F'|' 'index($0, "|") == 0 { print; fflush() }'
  preview_status=$?
  if (( preview_status != 0 )); then
    printf '\nPreflight failed: Pacman could not refresh repositories or calculate its preview. No packages were changed.\n'
    printf 'The Pacman error is shown above. This can happen when the network or a configured mirror is unavailable; reconnect and retry.\n'
    return 1
  fi

  awk -F'|' 'NF >= 4 && $1 ~ /^[[:alnum:]@._+-]+$/ && $2 != "" { print }' "$preview_file" >"$targets_file"
  target_count=$(wc -l <"$targets_file")
  if (( target_count == 0 )); then
    printf 'Pacman reports that this system is already up to date. No snapshot or upgrade is needed.\n'
    return 0
  fi

  pacman -Q >"$installed_file" 2>"$dbcheck_file"
  if [[ $? -ne 0 ]]; then
    printf 'Preflight blocked: Pacman could not read the installed package database. No packages were changed.\n'
    cat "$dbcheck_file"
    return 1
  fi

  LC_ALL=C pacman -Dk >"$dbcheck_file" 2>&1
  db_status=$?
  if (( db_status != 0 )); then
    local known_notice_errors
    known_notice_errors=$(grep -c . "$dbcheck_file" || true)
    if (( known_notice_errors == 2 )) \
      && grep -Fxq "error: 'CACHY_UPDATE_NOTICE': description file is missing" "$dbcheck_file" \
      && grep -Fxq "error: 'CACHY_UPDATE_NOTICE': file list is missing" "$dbcheck_file"; then
      printf 'Preflight note: ignoring CachyOS pacman’s known CACHY_UPDATE_NOTICE metadata warning; no dependency errors were reported.\n'
    else
      printf 'Preflight blocked: Pacman reported local package database or dependency errors. No packages were changed.\n\n'
      cat "$dbcheck_file"
      return 1
    fi
  fi

  df -Pk / /boot /boot/efi >"$disk_file" 2>/dev/null || true
  root_kib=$(awk 'NR > 1 && $6 == "/" { print $4; exit }' "$disk_file")
  boot_kib=$(awk 'NR > 1 && $6 == "/boot" { print $4; exit }' "$disk_file")
  efi_kib=$(awk 'NR > 1 && $6 == "/boot/efi" { print $4; exit }' "$disk_file")
  root_space=""
  boot_space=""
  efi_space=""
  [[ "$root_kib" =~ ^[0-9]+$ ]] && root_space=$(human_kib "$root_kib")
  [[ "$boot_kib" =~ ^[0-9]+$ ]] && boot_space=$(human_kib "$boot_kib")
  [[ "$efi_kib" =~ ^[0-9]+$ ]] && efi_space=$(human_kib "$efi_kib")
  pending_configs=$(find /etc -xdev -type f \( -name '*.pacnew' -o -name '*.pacsave' \) -print 2>/dev/null | wc -l)
  summary=$(plan_summary "$installed_file" "$targets_file" "$root_space" "$boot_space" "$efi_space" "$pending_configs")

  printf '\n%s\n' "$summary"
  printf 'Pacman checks: repository refresh and installed dependency check passed.\n'
  printf 'Pacman will calculate its native transaction summary after you proceed; it may still report removals, conflicts, or other issues.\n\n'

  while true; do
    read -r -p 'Proceed to the snapshot choice, or exit? [P/e] ' proceed_choice || return 0
    proceed_choice=${proceed_choice,,}
    case "$proceed_choice" in
      ''|p|proceed) break ;;
      e|exit)
        printf 'Exited. No packages were changed.\n'
        return 0
        ;;
      *) printf 'Choose P to proceed or E to exit.\n' ;;
    esac
  done

  has_snapper=0
  if command -v snapper >/dev/null 2>&1 && snapper list-configs 2>/dev/null | awk '$1 == "root" { found=1 } END { exit !found }'; then
    has_snapper=1
  fi
  has_timeshift=0
  if timeshift_is_configured; then has_timeshift=1; fi

  if (( has_snapper == 0 && has_timeshift == 0 )); then
    printf 'No usable Snapper root configuration or Timeshift backup is available.\n'
    confirm_without_backup || return 0
  else
    if (( has_snapper == 1 )); then
      snapshot_provider='Snapper root snapshot'
    else
      snapshot_provider='Timeshift restore point'
    fi

    while true; do
      read -r -p "Create a $snapshot_provider? [Y] create, [n] continue without backup, or [e] exit: " snapshot_choice || return 0
      snapshot_choice=${snapshot_choice,,}
      case "$snapshot_choice" in
        ''|y|yes)
          snapshot_created=0
          if (( has_snapper == 1 )); then
            if snapshot_id=$(sudo snapper -c root create --print-number --type single --description 'Before full system upgrade' 2>&1) &&
              [[ "$snapshot_id" =~ ^[0-9]+$ ]]; then
              printf 'Created Snapper root snapshot #%s. Separate subvolumes such as /home and /var are not included.\n' "$snapshot_id"
              snapshot_created=1
            else
              printf 'Snapper could not create a verified root snapshot.\n%s\n' "$snapshot_id"
              if (( has_timeshift == 1 )); then
                printf 'Trying the configured Timeshift backup instead.\n'
                if create_timeshift_snapshot; then snapshot_created=1; fi
              fi
            fi
          elif create_timeshift_snapshot; then
            snapshot_created=1
          else
            printf 'Timeshift could not create a verified restore point.\n'
          fi

          if (( snapshot_created == 1 )); then break; fi
          if confirm_without_backup; then break; else return 0; fi
          ;;
        n|no)
          printf 'Continuing without a pre-upgrade snapshot, as requested.\n'
          break
          ;;
        e|exit)
          printf 'Exited. No packages were changed.\n'
          return 0
          ;;
        *) printf 'Choose Y to create the backup, N to continue without one, or E to exit.\n' ;;
      esac
    done
  fi

  printf '\nStarting Pacman. Review its final transaction summary and confirm there to apply the upgrade.\n\n'
  sudo pacman -Syu
  local pacman_status=$?
  printf '\nPacman exited with status %s.\n' "$pacman_status"
  return "$pacman_status"
}

case "$action" in
  launch) open_terminal ;;
  run) run_preflight ;;
  *) printf 'Usage: system-upgrade.sh {launch|run}\n' >&2; exit 2 ;;
esac
