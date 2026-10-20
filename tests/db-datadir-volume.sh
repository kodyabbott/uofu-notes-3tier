#!/usr/bin/env bash
# Exercise the runtime storage guard with simulated MariaDB and block devices.
# No database, cloud access, package installation, or privileged writes occur.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
template="$here/../templates/db-bootstrap.sh.tftpl"
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

awk '/^retry\(\)/,/^}/' "$template" > "$scratch/guard"
awk '/^verify_datadir_volume\(\)/,/^}/' "$template" >> "$scratch/guard"
if ! grep -q '^verify_datadir_volume()' "$scratch/guard"; then
  echo "FAIL runtime data-volume guard missing"
  exit 1
fi
mkdir "$scratch/bin"
stub() {
  printf '#!/usr/bin/env bash\nset -eu\n%s\n' "$2" > "$scratch/bin/$1"
  chmod +x "$scratch/bin/$1"
}
stub mariadb '
  [ "$*" = "--batch --skip-column-names -e SELECT @@datadir" ]
  [ "$FAKE_FAILURE" != "query" ] || exit 1
  printf "%s\n" "$FAKE_DATADIR"
'
stub findmnt '
  [ "$*" = "--noheadings --output SOURCE --target $FAKE_DATADIR" ]
  [ "$FAKE_FAILURE" != "mount" ] || exit 1
  printf "%s\n" "$FAKE_SOURCE"
'
stub readlink '
  [ "$*" = "-f /dev/disk/by-id/expected-ebs" ]
  [ "$FAKE_FAILURE" != "device" ] || exit 1
  printf "%s\n" "/dev/nvme1n1"
'
stub systemctl 'printf "%s\n" "$*" >> "$GUARD_LOG"'
stub sleep ':'

failures=0
run_case() {
  local name=$1 source=$2 failure=$3 expected=$4 rc=0
  : > "$scratch/log"
  FAKE_DATADIR=/var/lib/mariadb/ FAKE_SOURCE="$source" FAKE_FAILURE="$failure" \
    GUARD_LOG="$scratch/log" PATH="$scratch/bin:$PATH" \
    bash -c 'set -euo pipefail; source "$1"; DEVICE=/dev/disk/by-id/expected-ebs; verify_datadir_volume' \
    _ "$scratch/guard" > "$scratch/out" 2>&1 || rc=$?
  if [ "$expected" = pass ] && [ "$rc" -eq 0 ] && [ ! -s "$scratch/log" ]; then
    echo "ok   $name"
  elif [ "$expected" = fail ] && [ "$rc" -ne 0 ] &&
       [ "$(cat "$scratch/log")" = "stop mariadb" ]; then
    echo "ok   $name (database stopped)"
  else
    echo "FAIL $name (exit $rc)"
    cat "$scratch/out" "$scratch/log"
    failures=$((failures + 1))
  fi
}

run_case "actual datadir on retained EBS" /dev/nvme1n1 none pass
run_case "package default datadir on root disk" /dev/nvme0n1p1 none fail
run_case "datadir query fails" /dev/nvme1n1 query fail
run_case "mount lookup fails" /dev/nvme1n1 mount fail
run_case "volume identity cannot resolve" /dev/nvme1n1 device fail
run_case "mount lookup returns empty source" "" none fail

[ "$failures" -eq 0 ]
