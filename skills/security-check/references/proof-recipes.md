# Proof recipes

Read-only commands and what each one proves. Adapt names to the project; the project's `security-profile.md` wins when it gives its own command.

Before running anything on a live system: it must change nothing, it must be light, and its output must not contain secret values or personal data. Pipe through `wc -l`, `cut`, `awk` or a hash when the raw output would.

Contents: [Where you check from](#where-you-check-from) · [AWS](#aws) · [Server](#server) · [Database](#database) · [HTTP from outside](#http-from-outside) · [Git and code](#git-and-code) · [Mac](#mac) · [What a proof does not prove](#what-a-proof-does-not-prove)

## Where you check from

Write it next to every result. The same check gives different answers from different places:

- A port "closed" from the office may be open to the internet, and the other way round. Test exposure from a network that is **not** on any allowlist (a phone hotspot, another server).
- A file "blocked" on the CDN may still be open through the bucket's own address or the old provider.
- A setting read from a console is the setting; a behavior tested from outside is the effect. For "is it private", you want the effect.
- **The right system.** Before trusting any answer, confirm you are looking at this project's account, server and database, not another project's or the test copy: print the cloud identity, the host name, the database name. A clean result from the wrong account is the most convincing kind of wrong.

## AWS

```bash
# First: which account and user am I? The default CLI profile may be another project's account.
# Export the profile: in zsh a flag kept in a variable ($P) is not split into words and the call fails.
export AWS_PROFILE=<name> AWS_DEFAULT_REGION=<region>
aws sts get-caller-identity --query '[Account,Arn]' --output text

# Root: MFA, access keys, signing certificates. Live values, not cached.
aws iam get-account-summary --query 'SummaryMap.{RootMFA:AccountMFAEnabled,RootKeys:AccountAccessKeysPresent,RootCerts:AccountSigningCertificatesPresent}'

# Users, their MFA devices, keys and last use
aws iam list-users --query 'Users[].[UserName,PasswordLastUsed]' --output text
aws iam list-mfa-devices --user-name <user> --query 'MFADevices[].EnableDate'
aws iam list-access-keys --user-name <user> --query 'AccessKeyMetadata[].[AccessKeyId,Status,CreateDate]' --output text
aws iam get-access-key-last-used --access-key-id <id> --query 'AccessKeyLastUsed.[LastUsedDate,ServiceName]'

# Rights
aws iam list-attached-user-policies --user-name <user>
aws iam list-groups-for-user --user-name <user>
aws iam get-role --role-name <role> --query 'Role.AssumeRolePolicyDocument'

# Buckets
aws s3api get-public-access-block --bucket <bucket>
aws s3api get-bucket-policy-status --bucket <bucket>
aws s3api get-bucket-versioning --bucket <bucket>
aws s3api get-bucket-encryption --bucket <bucket>

# Firewall: rules per group, and which group is on which server
aws ec2 describe-security-groups --query 'SecurityGroups[].{g:GroupName,rules:IpPermissions[].{from:FromPort,to:ToPort,cidr:IpRanges[].CidrIp,desc:IpRanges[].Description}}'
aws ec2 describe-instances --query 'Reservations[].Instances[].[Tags[?Key==`Name`]|[0].Value,PublicIpAddress,SecurityGroups[].GroupName]' --output text

# A random sample of real file names for probing. Names go to a scratch file, never to the screen; delete it after.
aws s3 ls s3://<bucket>/<prefix>/ | awk '{ $1=$2=$3=""; sub(/^ +/,""); print }' | sort -R | head -30 > "$SCRATCH/sample.txt"
<skill>/scripts/probe-links.sh --quiet https://<cdn-host> - < <(sed "s#^#/<prefix>/#" "$SCRATCH/sample.txt")

# Disks
aws ec2 describe-volumes --query 'Volumes[].[VolumeId,Encrypted,Size]' --output text

# Server's own identity: is the metadata service limited to session tokens (HttpTokens "required" = IMDSv2)?
aws ec2 describe-instances --query 'Reservations[].Instances[].[InstanceId,MetadataOptions.HttpTokens,IamInstanceProfile.Arn]' --output text

# Things shared with the outside: public snapshots and images, access from other accounts
aws ec2 describe-snapshots --owner-ids self --query 'length(Snapshots)'
aws accessanalyzer list-analyzers --query 'analyzers[].[name,status]' --output text

# File and CDN access logs: on or off (needed to answer "who read this file")
aws s3api get-bucket-logging --bucket <bucket>
aws cloudfront get-distribution-config --id <id> --query 'DistributionConfig.Logging.Enabled'

# Activity: Seoul (or the project's region) and us-east-1, where sign-in and IAM events are recorded
aws cloudtrail lookup-events --max-results 20 --region <region> --query 'Events[].[EventTime,EventName,Username]' --output text
aws cloudtrail lookup-events --max-results 20 --region us-east-1 --lookup-attributes AttributeKey=EventName,AttributeValue=ConsoleLogin --query 'Events[].[EventTime,Username]' --output text
aws cloudtrail describe-trails --query 'trailList[].[Name,IsMultiRegionTrail]'
aws guardduty list-detectors --region <region>
```

Traps:

- `generate-credential-report` returns a report cached for up to four hours. It will show a key that was deleted an hour ago. Use `get-account-summary` and the `list-*` calls for anything changed today.
- An access denied on a read call means "this user can't see it", so the item is Unknown, not OK. Some services (Lightsail, another account) need the console.
- Outputs that look like failures and are answers: `get-bucket-versioning` prints nothing (or `None`) when versioning was never turned on; `get-bucket-policy-status` fails with `NoSuchBucketPolicy` when the bucket has no policy; `get-bucket-logging` prints nothing when access logging is off.
- `aws s3 ls` shows times in the machine's local timezone.
- Anonymous listing test: `curl -s -o /dev/null -w '%{http_code}\n' https://<bucket>.s3.<region>.amazonaws.com/` should be 403.

## Server

Run over SSH as one command each, so nothing stays open. None of these change anything.

```bash
# Who can log in: keys per account (comment field only, never the key)
for f in /home/*/.ssh/authorized_keys /root/.ssh/authorized_keys; do echo "== $f"; sudo awk '{print $1, $NF}' "$f" 2>/dev/null; done

# Private keys left on the server
sudo find /home /root -maxdepth 3 -name 'id_*' ! -name '*.pub' -o -maxdepth 3 -name '*.pem' 2>/dev/null

# Password login and root login, as the daemon really runs
sudo sshd -T | grep -E '^(passwordauthentication|permitrootlogin|pubkeyauthentication)'

# What listens, and on which address (0.0.0.0 = every network)
sudo ss -tlnp | awk 'NR>1 {print $4, $6}'

# Secrets file: mode and owner only
stat -c '%a %U %n' <path>/.env

# Old dumps and exports
sudo find /home /root /tmp /var/backups -maxdepth 4 \( -name '*.dump' -o -name '*.sql' -o -name '*.sql.gz' -o -name '*.csv' -o -name '*.zip' \) -printf '%m %s %TY-%Tm-%Td %p\n' 2>/dev/null

# Logins, grouped by key fingerprint and address
sudo journalctl -u ssh --since '30 days ago' | grep 'Accepted' | awk '{print $(NF-5), $NF}' | sort | uniq -c | sort -rn

# Pending security updates and restart
apt list --upgradable 2>/dev/null | grep -ci security; [ -f /var/run/reboot-required ] && echo restart-pending

# Containers: published ports (0.0.0.0:PORT bypasses the host firewall), and who they run as
sudo docker ps --format '{{.Names}}\t{{.Ports}}'
for c in $(sudo docker ps -q); do sudo docker inspect -f '{{.Name}} user={{.Config.User}} privileged={{.HostConfig.Privileged}}' "$c"; done

# What is live: the commit or image the server runs, to compare with the reviewed branch
sudo docker ps --format '{{.Names}}\t{{.Image}}'

# Web log: count lines that carry secrets in the address. Counts only.
sudo grep -cE 'token=|code=|reset|otp=' /var/log/nginx/access.log
sudo nginx -T 2>/dev/null | grep -E 'log_format|access_log'
```

To prove a secret is shared between two files without reading it, hash on the server and compare the hashes:

```bash
sudo grep -E '^(DB_PASSWORD|REDIS_PASSWORD)=' <path>/.env | while IFS='=' read -r k v; do printf '%s %s\n' "$k" "$(printf '%s' "$v" | sha256sum | cut -c1-12)"; done
```

For whole files, copy nothing: run `scripts/env-compare.py` where both files are readable, or produce the hash list on each side with `env-compare.py --hashes <file>` and compare the two lists.

## Database

Production: ask first, and start every session with a timeout.

```sql
SET statement_timeout = '5s';
SET default_transaction_read_only = on;

-- Size and row estimates without scanning tables
SELECT relname, n_live_tup FROM pg_stat_user_tables ORDER BY n_live_tup DESC LIMIT 40;

-- Columns that probably hold personal data
SELECT table_name, column_name FROM information_schema.columns
WHERE table_schema = 'public'
  AND column_name ~* '(name|phone|email|birth|address|account|bank|business|ip|token|password)';

-- Roles: is the app a superuser?
SELECT rolname, rolsuper, rolcreaterole FROM pg_roles WHERE rolcanlogin;

-- Admin accounts that never signed in, or share one account
SELECT id, role, last_login_at IS NULL AS never_signed_in, created_at FROM users WHERE role = 'admin';
```

Never on production: `count(*)` over a big table with a `WHERE` on unindexed or JSON fields, `jsonb_each`, `jsonb_array_elements`, `LIKE '%...%'` over text columns, sorting a large table, anything without `LIMIT`. Use the newest backup restored locally, or an export file.

Checking whether a known weak password still works: compare it with the stored hash offline (read the hash, verify locally with the same hash function). Don't try sign-ins: they hit rate limits, leave alarming log lines, and may lock the account.

## HTTP from outside

```bash
# A private file, without a login. 401/403/404 = refused. 200/206 or a redirect to the file = open.
curl -s -o /dev/null -w '%{http_code} %{size_download}\n' '<url>'

# The same in the link forms that slip past prefix rules
<skill>/scripts/probe-links.sh https://<host> /<private-folder>/<real-file>

# Security headers on every host
for h in <site> <admin> <partner> <api>; do echo "== $h"; curl -sI "https://$h" | grep -iE '^(strict-transport|x-frame|x-content-type|content-security|referrer-policy)'; done

# CORS: a foreign origin must not be echoed back
curl -sI -H 'Origin: https://example.org' https://<api>/<any-path> | grep -i '^access-control-allow-origin'
curl -sI -H 'Origin: http://localhost:3000' https://<api>/<any-path> | grep -i '^access-control-allow-origin'

# An API that needs a login, called without one
curl -s -o /dev/null -w '%{http_code}\n' https://<api>/<admin-route>

# API docs
for p in docs api-docs swagger swagger-json; do curl -s -o /dev/null -w "$p %{http_code}\n" https://<api>/$p; done

# A port from outside (run from a network that is NOT allowlisted)
# macOS: -G limits the connect; without it a filtered port hangs about 75 s. Linux nc has no -G: use `timeout 5 nc -z <host> <port>`.
nc -z -G 5 -w 5 <host> 5432; echo "5432 exit=$?"     # 0 = open, non-zero = closed or filtered

# Which server really answers for a host name
curl -s -o /dev/null -w '%{remote_ip}\n' https://<host>/
```

**API documentation and debug pages:** generic paths (`/docs`, `/swagger`) prove nothing. Read the real paths from the code first (`grep -rn "SwaggerModule.setup" src`, the router's docs mount, the framework's default), then request those on every environment.

**Is the fix deployed, without server access?** Find something the change added that an outsider can see: a new route, a new header, a changed error text. Call it without a login and compare with a made-up route: a 401 or 403 where the made-up route gives 404 shows the new code is running. Say in the report that this is how it was judged.

**Am I on an allowlist?** You usually can't tell from inside. Read the firewall rules for source-limited entries; if none remain, the result holds for every network. If some remain, repeat the test from a network that is certainly not listed (a phone hotspot).

For a folder of private files, one refused link proves little. Take a random sample of real file names (20 or more, from the file list or the database), try each, and report "N of N refused". Also sample public files next to them, to show the block did not take too much.

Outside look at a whole host, and DNS:

```bash
# Leftover files, docs, source maps, secrets in scripts, headers, cookies, CORS. Docs paths come from the code.
EXTRA_PATHS="<the project's own docs and debug paths>" <skill>/scripts/outside-scan.sh https://<host> ...

# Every host name ever given a certificate
curl -s 'https://crt.sh/?q=%25.<domain>&output=json' | jq -r '.[].name_value' | sort -u

# Mail spoofing protection
dig +short TXT <domain> | grep -i spf; dig +short TXT _dmarc.<domain>

# Cookie flags and caching of a logged-in response (use a test account's cookie; don't print it)
curl -sI -b "$COOKIE" https://<host>/<personal-page> | grep -iE '^(cache-control|age|x-cache|cf-cache-status|vary):'
```

A redirect check: build the login or return link with an outside address as the target, plain and encoded (`//example.org`, `https:%2F%2Fexample.org`, `/\example.org`), follow it after signing in with a test account, and look at where the browser ends up.

## Git and code

```bash
# Secrets in history (use gitleaks if installed; say which tool and version)
gitleaks detect --source . --log-opts=--all --redact --no-banner
# Without a scanner: names of files that ever looked like secrets
git log --all --diff-filter=A --name-only --format= | grep -iE '(^|/)\.env|\.pem$|id_rsa|credentials|secret' | sort -u

# Env files tracked now
git ls-files | grep -iE '(^|/)\.env'

# Values shipped to the browser: names only
grep -rhoE '(NEXT_PUBLIC|VITE)_[A-Z0-9_]+' apps --include='*.ts' --include='*.tsx' --include='.env*' | sort -u

# Routes without a guard: start from the route list, then read the guards
grep -rnE '@(Controller|Get|Post|Patch|Put|Delete)\(' apps/backend/src | wc -l

# Dependencies that run on the server
pnpm audit --prod

# The versions really installed, for checking against an advisory
grep -nE "^  '?(next|react|react-dom|express|@nestjs/core)@[0-9]" pnpm-lock.yaml

# Supply-chain settings (see tools.md)
grep -nE 'minimumReleaseAge|onlyBuiltDependencies|ignore-scripts|min-release-age' pnpm-workspace.yaml .npmrc package.json 2>/dev/null
grep -rnE 'uses: [^ ]+@(v?[0-9]|main|master)' .github/workflows .gitea/workflows 2>/dev/null | wc -l   # actions pinned to a tag, not a commit
grep -rnE '(pnpm|npm|yarn) (install|i)( |$)' .github/workflows .gitea/workflows Dockerfile* 2>/dev/null | grep -vE 'frozen-lockfile|npm ci|--immutable'
```

Classify each scanner hit (real secret, test value, example, placeholder). "5 hits, none real" needs the five reasons.

## Mac

```bash
fdesetup status                                              # FileVault
/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate
diskutil info /Volumes/<drive> | grep -iE 'encrypted|file system'   # external drive. ExFAT or FAT with no "Encrypted" line = not encrypted
ssh-keygen -y -P '' -f ~/.ssh/<key> >/dev/null 2>&1 && echo 'NO passphrase' || echo 'has passphrase'
grep -hE '^(DB_HOST|DATABASE_URL|REDIS_HOST|DB_PORT)=' <repo>/apps/*/.env | sed -E 's#(://[^:]+:)[^@]+@#\1***@#'   # where local setup points; password masked
```

Only the machine you run on can be checked. Other people's machines are Unknown until they answer.

## What a proof does not prove

Say this in the report when it applies:

- **A refused link** proves that path form is refused from that network now. It says nothing about who opened it before.
- **"No sign in the logs"** covers only the period and the systems that keep logs. Name both.
- **A setting in a console** proves the setting, not the effect. Caches, other distributions and other addresses can still serve the old behavior.
- **A passing test or a merged PR** proves the code, not production.
- **An empty search** proves nothing if the search could not see everything (rights, region, retention).
- **A sample** proves the sample. Say the size: "120 of 120 sampled", not "all".
- **Someone's word** ("the client deleted it") is a claim until read back from the system. Write "the client says", then check.
