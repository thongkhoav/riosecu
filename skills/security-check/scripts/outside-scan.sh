#!/usr/bin/env bash
# outside-scan.sh: what can a visitor without a login learn from this host?
#
# Usage:  outside-scan.sh <base-url> [<base-url> ...]
#         outside-scan.sh https://www.example.com https://api.example.com
#
# Passive: about 40 anonymous GET requests per host, no cookies, no payloads.
# Changes nothing. Run it only against hosts the project owns.
#
# Checks: files left in the web root (.git, .env, dumps), judged by their
# content and not by the status code; API docs and debug pages; source maps;
# secret-looking strings in the page's scripts (the pattern name and a count
# are printed, never the value); security headers; cookie flags; version
# banners; CORS for a foreign origin; search-engine indexing.
#
# The built-in list of docs and debug paths is generic. Projects name theirs
# differently, so read the real paths from the code first (for example
# `grep -rn "SwaggerModule.setup" src`) and pass them:
#   EXTRA_PATHS="/api-doc-admin /internal/status" outside-scan.sh https://api.example.com
#
# Lines start with: FOUND (look at this), warn (weak, judge it), ok, info.
# Exit code 1 if any FOUND line was printed.

set -u
[ $# -ge 1 ] || { sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }

UA="Mozilla/5.0 (security self-check)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
found=0

get()      { curl -s --max-time 15 -A "$UA" --max-filesize 4000000 "$@" 2>/dev/null; }
code_of()  { curl -s -o /dev/null --max-time 15 -A "$UA" -w '%{http_code}' "$@" 2>/dev/null || echo 000; }
flag()     { echo "FOUND  $*"; found=$((found + 1)); }

scan() {
  local base="${1%/}" host; host="$(printf '%s' "$base" | sed -E 's#^https?://##; s#/.*##')"
  echo; echo "=== $base"

  # --- front page: headers, cookies, banners
  get -D "$TMP/h" -o "$TMP/index" "$base/" || true
  local status; status="$(head -1 "$TMP/h" 2>/dev/null | tr -d '\r')"
  [ -n "$status" ] || { echo "info   no reply"; return; }
  echo "info   $status"
  local hdr name
  for name in strict-transport-security content-security-policy x-frame-options x-content-type-options referrer-policy; do
    if grep -qi "^$name:" "$TMP/h"; then echo "ok     header $name"; else
      if [ "$name" = "x-frame-options" ] && grep -qi 'frame-ancestors' "$TMP/h"; then echo "ok     header frame-ancestors (in CSP)"; else echo "warn   header $name missing"; fi
    fi
  done
  for name in server x-powered-by x-aspnet-version; do
    hdr="$(grep -i "^$name:" "$TMP/h" | head -1 | tr -d '\r')"
    case "$hdr" in *[0-9].[0-9]*) echo "warn   version banner: $hdr" ;; "") ;; *) echo "info   $hdr" ;; esac
  done
  grep -i '^set-cookie:' "$TMP/h" | tr -d '\r' | while IFS= read -r c; do
    local cname miss=""; cname="$(printf '%s' "$c" | sed -E 's/^[Ss]et-[Cc]ookie: *([^=]+)=.*/\1/')"
    printf '%s' "$c" | grep -qi 'httponly' || miss="$miss HttpOnly"
    printf '%s' "$c" | grep -qi 'secure'   || miss="$miss Secure"
    printf '%s' "$c" | grep -qi 'samesite' || miss="$miss SameSite"
    if [ -n "$miss" ]; then echo "warn   cookie $cname lacks:$miss"; else echo "ok     cookie $cname flags"; fi
  done
  if grep -qi '^x-robots-tag:.*noindex' "$TMP/h" || grep -qiE '<meta[^>]+robots[^>]+noindex' "$TMP/index"; then
    echo "info   noindex is set (search engines told to stay out)"
  else
    echo "info   no noindex (fine for a public site; a problem for staging or admin)"
  fi

  # --- what does this host answer for a path that does not exist?
  local rnd="zz-$RANDOM$RANDOM" base_code base_size
  base_code="$(code_of "$base/$rnd")"
  base_size="$(get "$base/$rnd" | wc -c | tr -d ' ')"
  echo "info   unknown path answers $base_code, $base_size bytes"

  # --- files left in the web root: path | pattern that proves it is the real file
  local path pat body n
  while IFS='|' read -r path pat; do
    [ -n "$path" ] || continue
    body="$(get -r 0-4095 "$base$path" | LC_ALL=C tr -d '\000' | head -c 4096)"
    n="$(printf '%s' "$body" | LC_ALL=C grep -cE "$pat" || true)"
    if [ "${n:-0}" -gt 0 ]; then flag "$path is readable ($n matching lines; content not shown)"; fi
  done <<'EOF'
/.git/HEAD|^ref: refs/
/.git/config|^\[(core|remote)
/.env|^[A-Z][A-Z0-9_]*=
/.env.production|^[A-Z][A-Z0-9_]*=
/.env.local|^[A-Z][A-Z0-9_]*=
/.env.development|^[A-Z][A-Z0-9_]*=
/.npmrc|(_authToken|^registry=)
/docker-compose.yml|^services:
/backup.sql|(CREATE TABLE|INSERT INTO|PostgreSQL database dump|MySQL dump)
/dump.sql|(CREATE TABLE|INSERT INTO|PostgreSQL database dump|MySQL dump)
/database.sql|(CREATE TABLE|INSERT INTO|PostgreSQL database dump|MySQL dump)
/.DS_Store|Bud1
/phpinfo.php|phpinfo\(\)
/server-status|Apache Server Status
/.aws/credentials|aws_access_key_id
/id_rsa|BEGIN [A-Z ]*PRIVATE KEY
EOF
  echo "ok     web-root file checks done (16 paths, judged by content)"

  # --- API docs and debug pages: flagged when they answer 200 with a different page than an unknown path
  for path in /docs /api-docs /api-doc /api/docs /swagger /swagger-json /swagger-ui.html /api-json /api-doc-json /openapi.json /graphql /metrics /actuator /actuator/env /debug /_debug /package.json ${EXTRA_PATHS:-}; do
    local c s; c="$(code_of "$base$path")"
    if [ "$c" = "200" ]; then
      s="$(get "$base$path" | wc -c | tr -d ' ')"
      if [ "$c" != "$base_code" ] || [ "$s" != "$base_size" ]; then flag "$path answers 200 ($s bytes), not the unknown-path page"; fi
    fi
  done
  echo "ok     docs and debug page checks done (17 built-in paths${EXTRA_PATHS:+, plus EXTRA_PATHS})"
  # judged by content: single-page apps answer 200 for every path
  if get "$base/.well-known/security.txt" | head -c 2000 | grep -qiE '^Contact:'; then echo "info   security.txt present"; else echo "info   no security.txt"; fi

  # --- scripts on the front page: source maps and secret-looking strings
  local srcs src url i=0 maps=0
  srcs="$(grep -oE '<script[^>]+src="[^"]+"' "$TMP/index" | sed -E 's/.*src="([^"]+)".*/\1/' | grep -vE '^(https?:)?//' | head -8)"
  srcs="$srcs
$(grep -oE '<script[^>]+src="https?://'"$host"'[^"]+"' "$TMP/index" | sed -E 's/.*src="([^"]+)".*/\1/' | head -4)"
  : > "$TMP/all.js"
  for src in $srcs; do
    case "$src" in http*) url="$src" ;; /*) url="$base$src" ;; *) url="$base/$src" ;; esac
    i=$((i + 1))
    get "$url" > "$TMP/s.js" || continue
    cat "$TMP/s.js" >> "$TMP/all.js"
    local mapref; mapref="$(tail -c 400 "$TMP/s.js" | grep -oE 'sourceMappingURL=[^ ]+' | head -1)"
    local mc; mc="$(get -r 0-200 "${url%%\?*}.map" | grep -c '"version"' || true)"
    if [ "${mc:-0}" -gt 0 ]; then flag "source map is public: ${url%%\?*}.map"; maps=$((maps + 1))
    elif [ -n "$mapref" ]; then echo "warn   script points to a source map ($mapref) that did not open: ${url##*/}"; fi
  done
  echo "info   $i scripts read from the front page, $maps public source maps"
  local label rx k
  while IFS='|' read -r label rx; do
    [ -n "$label" ] || continue
    k="$(LC_ALL=C grep -oE -e "$rx" "$TMP/all.js" | sort -u | wc -l | tr -d ' ')"
    [ "$k" -gt 0 ] && flag "$k string(s) in the scripts look like: $label (value not shown)"
  done <<'EOF'
AWS access key|AKIA[0-9A-Z]{16}
private key block|-----BEGIN [A-Z ]*PRIVATE KEY
payment secret key (sk_live / sk_test / live_sk / test_sk)|(sk_live_|sk_test_|live_sk_|test_sk_)[0-9A-Za-z]{10,}
GitHub token|gh[pousr]_[A-Za-z0-9]{36}
Slack token|xox[baprs]-[A-Za-z0-9-]{10,}
JWT (a signed token left in the code)|eyJ[A-Za-z0-9_-]{20,}\.eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{10,}
database URL with a password|(postgres(ql)?|mysql|mongodb(\+srv)?|redis)://[^:/"' ]+:[^@/"' ]+@
EOF
  k="$(LC_ALL=C grep -oE '[A-Z0-9_]*(SECRET|PRIVATE_KEY|PASSWORD)[A-Z0-9_]*' "$TMP/all.js" | sort -u | tr '\n' ' ')"
  [ -n "$k" ] && echo "warn   names in the scripts worth a look: $k"
  k="$(LC_ALL=C grep -oE 'AIza[0-9A-Za-z_-]{35}' "$TMP/all.js" | sort -u | wc -l | tr -d ' ')"
  [ "$k" -gt 0 ] && echo "info   $k Google/Firebase browser key(s): public by design, check they are restricted by site in the console"

  # --- CORS: does the host trust any origin?
  hdr="$(curl -s -o /dev/null -D - --max-time 15 -A "$UA" -H 'Origin: https://evil.example.org' "$base/" 2>/dev/null | grep -i '^access-control-allow-origin:' | tr -d '\r')"
  case "$hdr" in
    *evil.example.org*) flag "CORS echoes a foreign origin: $hdr" ;;
    *'*'*) echo "warn   CORS allows any origin (fine only for public, cookie-less data): $hdr" ;;
    *) echo "ok     CORS does not allow a foreign origin" ;;
  esac
}

for b in "$@"; do scan "$b"; done
echo; echo "-- $found FOUND line(s). A FOUND line is a lead: open it by hand and judge it."
[ "$found" -eq 0 ]
