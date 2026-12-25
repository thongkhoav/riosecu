# Scanners and when to use them

Tools speed up the dull parts and miss the important ones: no scanner finds "account B can read account A's order" or "the export drive is not encrypted". Use them for breadth, then read the code and test by hand for depth. Every tool result is a lead to classify, not a finding to paste.

Rules for running tools:

- **Check what is installed first** (`command -v <tool>`). Installing software is the user's decision: say which tools would help and why, and ask once. Without them, use the manual fallback in the last column.
- **Passive on production, active only on test.** A passive tool reads what any visitor gets. An active scanner sends attack payloads, fills forms, and can create junk data, trigger alerts, lock accounts or send real messages. Active scans run against the test environment only, with the user's yes, at a low rate.
- **Only the project's own systems.** Never scan a third party's servers (the old hosting platform, a chat or payment provider). Check those through the project's account in their console.
- **Keep the output private.** Scanner reports contain paths, versions and sometimes secrets: write them to the ignored notes folder, and redact secrets (`--redact` or equivalent).
- **Record the tool and version** next to any result quoted in a report.

## What to run

| Looking for | Tool | Reads or sends | Safe on production? | Command | Without the tool |
|---|---|---|---|---|---|
| Secrets in Git history | gitleaks | Reads the repo | Yes (local) | `gitleaks detect --source . --log-opts=--all --redact --no-banner` | File-name search in history (see `proof-recipes.md`) and pattern greps over `git log -p` |
| Secrets, with a check whether they are live | trufflehog | Reads the repo, and **by default tries each found credential against its provider** | Local, but add `--no-verification` unless the user wants live checks: a verification call uses the leaked secret and shows up in the provider's logs | `trufflehog git file://. --no-verification` | gitleaks |
| Known holes in dependencies | `pnpm audit --prod` / `npm audit --omit=dev`, osv-scanner | Reads lockfiles, queries a public database | Yes (local) | `osv-scanner scan -r .` | The framework's advisory page, by hand, for the packages on the request path |
| Risky code patterns | semgrep | Reads source | Yes (local) | `semgrep scan --config p/owasp-top-ten --config p/secrets --config p/nodejs --error` | The greps in `code-vulnerabilities.md` |
| Holes in container images, Dockerfiles, lockfiles, IaC | trivy | Reads files and images | Yes (local) | `trivy fs --scanners vuln,secret,misconfig .`; `trivy image <image>` | Read the Dockerfile: base image age, `USER`, secrets copied in |
| Cloud account settings against a benchmark | prowler (AWS, Azure, GCP), with the CIS Foundations Benchmark | Reads the account through the API | Yes, with a **read-only** role (`SecurityAudit` / `ViewOnlyAccess`). Hundreds of API calls: fine, but tell the user | `prowler aws --profile <profile> --compliance <cis id> --output-formats csv` (list ids with `prowler aws --list-compliance`) | The AWS section of `proof-recipes.md` |
| Web headers, cookies, TLS | Mozilla HTTP Observatory, testssl.sh, `curl -I` | A few requests | Yes | `testssl.sh --quiet --severity HIGH https://<host>` | `curl -sI`, `openssl s_client -connect <host>:443 -servername <host>` |
| Files left on a web host, source maps, banners | `scripts/outside-scan.sh` | About 40 GET requests per host | Yes | `outside-scan.sh https://<host> ...` | The table in `leak-hunting.md` |
| Common web holes, passively | OWASP ZAP baseline scan | Crawls and reads; no attacks | Yes, lightly | `zap-baseline.py -t https://<host> -m 2` | Manual pass 1 in `leak-hunting.md` |
| Common web holes, actively | OWASP ZAP full scan, nuclei | **Sends attack payloads** | **No. Test only**, with a yes, rate-limited (`nuclei -rl 10`), excluding paths that send messages or spend money | `nuclei -u https://<test-host> -severity medium,high,critical -rl 10` | Manual tests from `code-vulnerabilities.md` |
| Open ports | nmap, `nc` | Connection attempts | Own hosts only, a short port list | `nmap -Pn --top-ports 100 <host>` | `nc -z -w 5 <host> <port>` for the ports that matter |
| Forgotten subdomains | Certificate logs (crt.sh), subfinder (passive sources) | Public data only | Yes | See `leak-hunting.md` | DNS zone export |
| Location and device data in files | exiftool; macOS `mdls`, `sips -g all` | Reads local files | Local copies only | `exiftool -gps:all -r <folder> \| grep -c 'GPS Position'` | `mdls -name kMDItemLatitude <file>` |

## Supply chain: settings to look for

Hijacked packages usually live a few hours before they are pulled, and do their damage at install time. Three settings blunt most of it. Check them in the repo and in CI:

| Setting | Where | What to look for |
|---|---|---|
| Release-age gate: don't install versions younger than N days | pnpm: `minimumReleaseAge` in `pnpm-workspace.yaml` (**minutes**: 4320 = 3 days; available in pnpm 10.16 and later). npm: `min-release-age` (days; recent npm 11). Yarn 4.10+: `npmMinimalAgeGate` | Present, and at least a few days. A value like `3` in pnpm means three minutes |
| Install scripts off by default | pnpm 10+: only packages in `onlyBuiltDependencies` run scripts. npm: `ignore-scripts=true` in `.npmrc` | An allowlist that is short and understood |
| Locked installs in CI | `pnpm install --frozen-lockfile` / `npm ci` | No plain `install` in build and deploy jobs |
| Registry signatures | `npm audit signatures` in CI | Runs; provenance alone is not proof (hijacked packages have shipped with valid attestations) |
| CI actions pinned | Workflow files: third-party actions pinned to a commit hash, not a tag | Tags can be moved to malicious code |
| Tokens in CI | Publish and deploy tokens: short-lived, scoped, not available to pull requests from forks; self-hosted runners don't build untrusted code | A stolen CI token is how these attacks spread |
| Base images | Dockerfiles: pinned tag or digest, recent, non-root `USER` | |

**Checking a project against a published list of bad versions:** take the advisory's list of `name@version`, and search the lockfile for the exact strings (`grep -nF -f bad-versions.txt pnpm-lock.yaml`). Check every lockfile in the repo and the one used to build what is live. If one matches: treat every secret that was present on any machine that installed it (developer laptops, CI) as stolen, and rotate them.

## Reading the results

- **Dependency audits are noisy.** Sort by: does it run on the server, is it on the request path, is there a real way to reach it with outside input. "6 critical, 91 high" becomes "three to update first".
- **A clean scan is not an OK.** It means the tool's rules found nothing in what the tool could see. Write which tool, which rule set, and what it does not cover.
- **Benchmarks include things that don't fit a small project.** Mark those "not applicable, because ...", don't fail them silently and don't fix them blindly.
- **Re-run after fixes**, with the same command, and keep both outputs.
