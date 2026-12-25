#!/usr/bin/env bash
# probe-links.sh: does a private path open without a login, in any link form?
#
# Usage:  probe-links.sh [--quiet] [--expect private|open] <base-url> <path> [<path> ...]
#         probe-links.sh https://img.example.com /contracts/abc.pdf
#         probe-links.sh --expect open https://img.example.com /images/logo.webp
#         probe-links.sh --quiet https://img.example.com - < sample.txt
#
# A path of "-" reads paths from standard input, one per line (for a sampled
# list of real file names). --quiet prints only problems and the summary, so
# private file names stay off the screen.
# To test a way around the CDN, run it again with the bucket's own address as
# the base URL.
#
# Sends anonymous GET requests only (first byte, no cookies). Changes nothing.
# For each path it tries the plain form and the forms that slip past prefix
# rules: encoded letters, double encoding, extra slashes, dot segments, upper
# case. Prints the status of each and a summary line.
#
# --expect private (default): any 2xx/3xx is reported as OPEN, exit code 1.
# --expect open: for public files next to the private ones; only the plain
#   form is tried, and anything but 2xx is reported as BLOCKED, exit code 1.
#
# Use a real file name: a made-up one returns 403 or 404 on most storage
# whether the folder is protected or not, which proves nothing.

set -u

expect="private"; quiet=0
while :; do
  case "${1:-}" in
    --quiet)  quiet=1; shift ;;
    --expect) expect="${2:-}"; shift 2 ;;
    *) break ;;
  esac
done
say() { [ "$quiet" -eq 1 ] || echo "$@"; }
if [ "$expect" != "private" ] && [ "$expect" != "open" ]; then
  echo "--expect must be 'private' or 'open'" >&2; exit 2
fi
if [ $# -lt 2 ]; then
  sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; exit 2
fi

base="${1%/}"; shift
bad=0; total=0; silent=0; files=0

status() {
  # --path-as-is keeps dot segments and double slashes as written.
  curl -s -o /dev/null --path-as-is --max-time 15 -r 0-0 -w '%{http_code}' "$1" 2>/dev/null || echo "000"
}

variants() {
  local p="$1"                       # starts with /
  local rest="${p#/}"                # contracts/a.pdf
  local first="${rest%%/*}"          # contracts
  local tail="${rest#"$first"}"      # /a.pdf
  local c="${first:0:1}"
  local hex; hex=$(printf '%02x' "'$c")
  local upper; upper="$(printf '%s' "$c" | tr '[:lower:]' '[:upper:]')${first:1}"
  printf '%s\n' \
    "$p" \
    "/%${hex}${first:1}${tail}" \
    "/%25${hex}${first:1}${tail}" \
    "//${rest}" \
    "/./${rest}" \
    "/x/../${rest}" \
    "/x/%2e%2e/${rest}" \
    "/${upper}${tail}" \
    "/%2F${rest}" \
    "${p}?x=1"
}

paths() { for a in "$@"; do if [ "$a" = "-" ]; then cat; else printf '%s\n' "$a"; fi; done; }
while IFS= read -r path; do
  [ -n "$path" ] || continue
  files=$((files + 1))
  case "$path" in /*) ;; *) path="/$path" ;; esac
  if [ "$expect" = "open" ]; then
    code=$(status "$base$path"); total=$((total + 1))
    case "$code" in
      2*) say "ok       $code  $path" ;;
      *)  echo "BLOCKED  $code  $path"; bad=$((bad + 1)) ;;
    esac
    continue
  fi
  while IFS= read -r v; do
    code=$(status "$base$v"); total=$((total + 1))
    case "$code" in
      2*|3*) echo "OPEN     $code  $v"; bad=$((bad + 1)) ;;
      000*)  echo "no-reply 000  $v"; silent=$((silent + 1)) ;;
      *)     say "refused  $code  $v" ;;
    esac
  done < <(variants "$path")
done < <(paths "$@")

if [ "$expect" = "open" ]; then
  echo "-- $files files: $((total - bad)) of $total public paths load, $bad blocked"
else
  echo "-- $files files: $((total - bad - silent)) of $total link forms refused, $bad OPEN, $silent no reply"
  [ "$silent" -eq 0 ] || echo "   no reply proves nothing: check the address and the network, then run again"
fi
[ "$bad" -eq 0 ] && [ "$silent" -eq 0 ]
