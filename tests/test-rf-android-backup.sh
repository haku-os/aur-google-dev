#!/usr/bin/env bash
set -Eeuo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUP_BIN="$REPO_ROOT/rf-android-backup"

PASS=0
FAIL=0

pass() { printf 'ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf 'FAIL %s\n' "$1" >&2; FAIL=$((FAIL + 1)); }
check() { local d="$1"; shift; if "$@" >/dev/null; then pass "$d"; else fail "$d"; fi; }

check "rf-android-backup es ejecutable" [ -x "$BACKUP_BIN" ]
check "rf-android-backup sintaxis bash válida" bash -n "$BACKUP_BIN"
check "rf-android-backup sin rutas /home/ hardcodeadas" [ -z "$(grep -F '/home/' "$BACKUP_BIN" || true)" ]
check "rf-android-backup --help funciona" "$BACKUP_BIN" --help

for cmd in pair connect devices inventory backup open-perms; do
  check "expone subcomando $cmd" grep -Eq "^[[:space:]]+${cmd}\)" "$BACKUP_BIN"
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
target="$tmp/backup-dest"
mkdir -p "$target/sub"
printf 'ok\n' >"$target/sub/file.jpg"
chmod 700 "$target/sub"
chmod 600 "$target/sub/file.jpg"

check "open-perms termina con 0" "$BACKUP_BIN" open-perms "$target"
check "open-perms deja raíz en 777" [ "$(stat -c '%a' "$target")" = "777" ]
check "open-perms deja subcarpeta en 777" [ "$(stat -c '%a' "$target/sub")" = "777" ]
check "open-perms deja archivo en 666" [ "$(stat -c '%a' "$target/sub/file.jpg")" = "666" ]

printf 'test-rf-android-backup: %d ok, %d fallas\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
