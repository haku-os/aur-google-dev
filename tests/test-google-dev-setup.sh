#!/usr/bin/env bash
set -Eeuo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/google-dev-setup"

PASS=0
FAIL=0

pass() { printf 'ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf 'FAIL %s\n' "$1" >&2; FAIL=$((FAIL + 1)); }

assert_contains() {
  local label="$1" text="$2" pat="$3"
  if grep -Eq "$pat" <<<"$text"; then
    pass "$label"
  else
    fail "$label (no se encontró /$pat/)"
  fi
}

assert_not_contains() {
  local label="$1" file="$2" pat="$3"
  if grep -Eq "$pat" "$file"; then
    fail "$label (encontrado patrón prohibido /$pat/ en $file)"
  else
    pass "$label"
  fi
}

# Higiene de código: nunca chmod -R g+rwX ni mkdir sobre /z* o /opt/android-sdk
assert_not_contains "google-dev-setup sin chmod -R g+rwX" "$SCRIPT" 'chmod -R g\+rwX'
assert_not_contains "google-dev-setup no crea /z" "$SCRIPT" 'mkdir .*/z'
assert_not_contains "google-dev-setup no crea /opt/android-sdk" "$SCRIPT" 'mkdir .*android-sdk'

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

root="$tmp/root"
bin="$tmp/bin"
log="$tmp/calls.log"
mkdir -p "$bin" \
  "$root/usr/lib/jvm/java-21-openjdk" \
  "$root/opt/android-sdk/cmdline-tools/latest/bin" \
  "$root/usr/bin" \
  "$root/dev"
: >"$root/usr/bin/google-chrome-stable"
: >"$root/dev/kvm"
: >"$log"

cat >"$bin/archlinux-java" <<SH
#!/usr/bin/env bash
if [[ "\${1:-}" == "get" ]]; then
  cat "$tmp/java-current" 2>/dev/null || echo "java-17-openjdk"
elif [[ "\${1:-}" == "set" ]]; then
  printf '%s\n' "\$2" >"$tmp/java-current"
  printf 'archlinux-java set %s\n' "\$2" >>"$log"
fi
SH

cat >"$bin/getent" <<SH
#!/usr/bin/env bash
if [[ "\${1:-}" == "group" && "\${2:-}" == "wheel" ]]; then
  echo "wheel:x:998:root,alice,bob"
elif [[ "\${1:-}" == "group" && "\${2:-}" == "adbusers" ]]; then
  [[ -f "$tmp/has-adbusers" ]] && echo "adbusers:x:997:\$(cat "$tmp/adbusers-members" 2>/dev/null || true)"
elif [[ "\${1:-}" == "group" && "\${2:-}" == "kvm" ]]; then
  echo "kvm:x:996:\$(cat "$tmp/kvm-members" 2>/dev/null || true)"
fi
SH

cat >"$bin/groupadd" <<SH
#!/usr/bin/env bash
touch "$tmp/has-adbusers"
printf 'groupadd %s\n' "\$*" >>"$log"
SH

cat >"$bin/usermod" <<SH
#!/usr/bin/env bash
printf 'usermod %s\n' "\$*" >>"$log"
SH

cat >"$root/opt/android-sdk/cmdline-tools/latest/bin/sdkmanager" <<SH
#!/usr/bin/env bash
printf 'sdkmanager %s\n' "\$*" >>"$log"
mkdir -p "$root/opt/android-sdk/platforms/android-35" "$root/opt/android-sdk/build-tools/35.0.0"
SH

cat >"$bin/python3" <<'SH'
#!/usr/bin/env bash
if [[ -f "${MOCK_PY_SDK:-/nonexistent}" ]]; then
  exit 0
fi
exit 1
SH

cat >"$bin/pip" <<SH
#!/usr/bin/env bash
printf 'pip %s\n' "\$*" >>"$log"
touch "$tmp/py-sdk-installed"
SH

chmod +x "$bin/"* "$root/opt/android-sdk/cmdline-tools/latest/bin/sdkmanager"

# 1. Modo --check: solo lectura, no llama mutadores
out_check="$(PATH="$bin:/usr/bin:/bin" MOCK_PY_SDK="$tmp/py-sdk-installed" bash "$SCRIPT" --root "$root" --check)"
assert_contains "--check reporta Java distinto" "$out_check" 'java-17-openjdk'
assert_contains "--check reporta falta adbusers" "$out_check" 'adbusers'
assert_contains "--check reporta KVM activo" "$out_check" 'KVM disponible'
assert_contains "--check reporta falta symlink Chrome" "$out_check" 'Falta symlink'
if [[ ! -s "$log" ]]; then
  pass "--check no muta el sistema"
else
  fail "--check ejecutó mutaciones: $(cat "$log")"
fi

# 2. Modo apply en sandbox
out_apply="$(PATH="$bin:/usr/bin:/bin" MOCK_PY_SDK="$tmp/py-sdk-installed" bash "$SCRIPT" --root "$root")"
assert_contains "configura Java 21" "$(cat "$log")" 'archlinux-java set java-21-openjdk'
assert_contains "crea grupo adbusers" "$(cat "$log")" 'groupadd -r adbusers'
assert_contains "añade alice a kvm,adbusers" "$(cat "$log")" 'usermod -aG kvm,adbusers alice'
assert_contains "añade bob a kvm,adbusers" "$(cat "$log")" 'usermod -aG kvm,adbusers bob'
assert_not_contains "no añade root a grupos" "$log" 'usermod .*root'
assert_contains "aprovisiona android-35 con sdkmanager" "$(cat "$log")" "sdkmanager --sdk_root=$root/opt/android-sdk"
assert_contains "instala Python SDK vía pip" "$(cat "$log")" 'pip install --break-system-packages --quiet google-antigravity'
if [[ -L "$root/usr/local/bin/google-chrome" && "$(readlink "$root/usr/local/bin/google-chrome")" == "/usr/bin/google-chrome-stable" ]]; then
  pass "crea symlink global de google-chrome en sandbox"
else
  fail "symlink google-chrome ausente o incorrecto"
fi
assert_contains "reporta KVM disponible en apply" "$out_apply" 'KVM disponible'

printf 'test-google-dev-setup: %d ok, %d fallas\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
