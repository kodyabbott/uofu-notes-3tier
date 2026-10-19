#!/usr/bin/env bash
# Exercises the failure path of templates/app-bootstrap.sh.tftpl with every
# external command stubbed. Nothing is installed, fetched or written outside
# a temporary directory. Run from anywhere: tests/app-bootstrap-failure.sh
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
template="$here/../templates/app-bootstrap.sh.tftpl"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# Render the template the way Terraform would for the values the script reads.
sed -e 's/\${region}/us-east-1/g' \
    -e 's#\${db_password_parameter}#/notes/db/password#g' \
    -e 's/\${db_host}/10.0.20.10/g' \
    -e 's/\$\${/${/g' \
    "$template" > "$work/bootstrap"
chmod +x "$work/bootstrap"

mkdir "$work/bin"
stub() {
  printf '#!/usr/bin/env bash\n%s\n' "$2" > "$work/bin/$1"
  chmod +x "$work/bin/$1"
}
stub sleep ':'
stub systemctl ':'
stub snap 'exit 1'
stub shutdown 'echo "shutdown $*" >> "$STUB_LOG"'

failures=0
run_case() {
  local name=$1 apt_body=$2 aws_body=$3
  stub apt-get "$apt_body"
  stub aws "$aws_body"
  : > "$work/log"
  local rc=0
  STUB_LOG="$work/log" PATH="$work/bin:$PATH" "$work/bootstrap" >"$work/out" 2>&1 || rc=$?
  if [ "$rc" -ne 0 ] && grep -q '^shutdown -h +10' "$work/log"; then
    echo "ok   $name (exit $rc, shutdown scheduled)"
  else
    echo "FAIL $name (exit $rc)"; cat "$work/out" "$work/log"; failures=$((failures + 1))
  fi
}

run_case "apt update never succeeds"      'exit 100' 'exit 1'
run_case "packages install, SSM read fails" ':'        'exit 254'

[ "$failures" -eq 0 ]
