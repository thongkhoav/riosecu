# Checklist

Twelve areas. Each item says what to look at and what counts as proof. Skip an item only with a reason ("no file uploads in this project"). Commands are in `proof-recipes.md`.

Contents: [Which items to run](#which-items-to-run) · [1 Personal data](#1-where-personal-data-lives) · [2 Access](#2-who-can-get-in) · [3 Secrets](#3-secrets) · [4 Application](#4-application) · [5 Integrations](#5-integrations-and-callbacks) · [6 Backups](#6-backups-and-recovery) · [7 Test environment](#7-test-environment) · [8 Monitoring](#8-monitoring-and-signs-of-misuse) · [9 Developer machines and code host](#9-developer-machines-and-code-host) · [10 Supply chain and build](#10-supply-chain-and-build) · [11 Outside exposure](#11-outside-exposure) · [12 Readiness and law](#12-readiness-and-law) · [Coverage against standards](#coverage-against-standards)

## Which items to run

| Situation | Run |
|---|---|
| Full check, or a review asked by a PM, CTO or client | Everything |
| Someone left the project | 2 (every row, searching for that person), 3.4, 9.5, 9.6, and the third-party consoles in 2.9 |
| Before a launch or a site switch | 1.3, 1.4, 2.5–2.8, 3.2, 4 (all), 5 (all), 6.1, 8.1 |
| Before or after a data import or wipe | 1 (all), 2.8 (does the wipe restore old admin passwords?), 6.1, 7.1, and every trap in the profile |
| After an incident or a breach elsewhere in the company | 2 (all), 3 (all), 8 (all), 9 (all) |
| "Is this file / page / API private?" | 1.3, 1.4, 4.1, 4.2 for that one thing |
| Re-check the open items | The ledger's open rows only, then anything a fix could have affected |
| Quick outside look (15 minutes, no access needed) | 11 (all) with `scripts/outside-scan.sh` on every host, 4.10, 4.13, 2.6 |
| A new feature that handles personal data, files or money | 1.1, 1.4, 1.12, 4.1–4.5, 4.17–4.24 for that feature, and the matching sections of `code-vulnerabilities.md` |
| A code-only check (no access to the live system) | 3.2, 3.3, 4 (all, by reading), 10 (all); everything else is Unknown |
| A new framework or package advisory is announced | 4.14, 4.25, 10.1, 10.6: the running version, not the one in `package.json` |
| A leak is suspected or was found | Stop and tell the user first. Then `leak-hunting.md` ("Was it already taken?"), 8 (all), 12.1 |

## 1. Where personal data lives

You can't protect data you haven't located. Build the map first; it also answers "what did we lose" if something goes wrong.

| # | Item | Look at | Proof |
|---|---|---|---|
| 1.1 | Data map | Every table with names, phones, emails, addresses, birth dates, IDs, bank accounts, business numbers, balances; raw import or archive tables; free-text fields where people type such things | Table list with row counts (light counts only), and the list of personal fields. Include data types people forget: birth date, last login IP, social login IDs |
| 1.2 | Encryption at rest | Which fields the app encrypts and where the key lives; disk encryption on the server and the database volume | Field list from code plus a sample row showing ciphertext; the volume's encryption flag. A key in `.env` on the same disk protects against a stolen dump, not a stolen server: say so |
| 1.3 | File storage listing and public access | Every bucket: public access block, bucket policy, whether listing is refused | Account and bucket settings, plus an anonymous listing attempt from outside |
| 1.4 | Private files behind a public address | Does a CDN or public URL serve the whole bucket? Contracts, IDs, licenses, request photos, inspection photos, exports stored beside public images | Open known private paths without a login, in several link forms (`scripts/probe-links.sh`). Sample at least 20 real files per folder. List the folders the block does **not** cover |
| 1.5 | Hidden data in files | GPS location and device data in uploaded photos, author names in PDFs | Count files with location data on a sample or the full set, with the tool used. A home address can sit inside a photo |
| 1.6 | Copies at the previous provider | Files and data still on the old platform, old CDN, old form tool | Sample of old links opened without a login; who can delete them |
| 1.7 | Application logs | Phones, emails, tokens, full request bodies in logs; how long they are kept | Pattern search of the current log (counts, not contents) |
| 1.8 | Web server logs | Full URLs with query strings: reset links, login codes, callback tokens, search terms | Count of log lines matching those patterns; the log format line; retention |
| 1.9 | Exports and dumps on the server | Old dumps in home folders and `/tmp`, their permissions | File list with size, date and mode |
| 1.10 | Exports off the server | External drives, laptops, shared drives, chat attachments holding exports or dumps; whether those are encrypted | The owner's statement plus a disk encryption check where you can run it. Say exactly what is in the export: "the full member export with bank accounts", not "some files" |
| 1.11 | Payment data | Whether card data ever touches our servers | Code path and one stored payment row |
| 1.12 | Data sent to outside tools | Personal fields pushed to analytics, ad pixels, error tracking, session replay, chat widgets, push payloads, message bodies | The outgoing requests of a logged-in page (network tab) and the SDK calls in code; compare with the privacy policy |
| 1.13 | Personal data in URLs | Emails, phones, tokens, order lookups in query strings: they land in logs, analytics, history and `Referer` | Route list and one day of web log patterns (counts) |
| 1.14 | Retention and deletion | What stays after an account is closed; old exports, dumps and import files with no delete date; data from the previous system | One closed test account traced through tables, files and third parties; the list of old copies with an owner and a date each |
| 1.15 | Links to private files | Lifetime of signed links; links sent by email or SMS or written to logs; links that still work after access is revoked | Expiry in code; one old link tried |

## 2. Who can get in

| # | Item | Look at | Proof |
|---|---|---|---|
| 2.1 | Cloud account owner (root) | MFA on, no access keys, no signing certificates, who holds it | Live account summary. Credential reports are cached for hours: don't use one to prove a change made today |
| 2.2 | Cloud users | Every user: MFA, console password, last sign-in, people who left | User list with MFA devices and last-used dates |
| 2.3 | Cloud keys | Age and last use of every access key; keys of people who left | Key list with creation and last-used dates |
| 2.4 | Cloud rights | Who can edit users and rights, read backups, read every bucket; deploy roles usable from any branch | Attached policies per user and role, and the trust conditions of deploy roles |
| 2.5 | Server logins | `authorized_keys` for every account including root; password login off; private keys **stored on** the server; the original provisioning key | The files, the SSH daemon's effective settings, and the login history matched to known keys |
| 2.6 | Open ports | What answers from the internet; database, cache and admin ports allowed from "office" addresses | Firewall rules, plus a connection attempt **from outside** the allowed networks |
| 2.7 | Database and cache | Password set, not public, separate passwords per service, app not connecting as superuser, config file readable by the owner only | Listening addresses, role list, file modes; hash comparison to show shared passwords |
| 2.8 | Admin site | Shared accounts, test or seed passwords still valid, password rules, second factor, session length, accounts that never signed in | Account list with last sign-in; check known test passwords against the stored hashes (never by signing in repeatedly); note that a wipe or seed can bring an old password back |
| 2.9 | Third-party consoles | Member lists and roles in every tool: chat, SMS and email provider, payment, push, social login apps, DNS, analytics, error tracking, code host | The list from each console's owner. What you could not see is Unknown, with the owner named. Check what the lowest role can do: in some tools it can export every customer |
| 2.10 | Second login step on consoles | MFA or two-step for each member in each console | Console setting or the owner's screenshot |
| 2.11 | Server's own cloud identity | The instance role's rights; metadata service requires a session token (IMDSv2), so a request-forgery bug can't read the role's keys | `describe-instances` metadata options and the role's policies |
| 2.12 | Containers | Ports published by Docker (they bypass the host firewall), containers running as root, the Docker socket mounted into a container, old base images | `docker ps` port column, the compose files, image age |
| 2.13 | Getting around the front door | The origin server or bucket reachable directly, skipping the CDN's rules; admin tools (database UI, queue dashboard, mail catcher) on a public port or path | The origin's own address and the bucket's own address tried from outside |

## 3. Secrets

| # | Item | Look at | Proof |
|---|---|---|---|
| 3.1 | Where they live | Server env files, CI secrets, copies on laptops; file permissions | Paths and modes, names only |
| 3.2 | Public values | Everything shipped to the browser (`NEXT_PUBLIC_*`, `VITE_*`, config embedded in pages) is meant to be public | Name list, and a search of the built bundle for secret-looking names |
| 3.3 | Git history | Real secrets ever committed, in this repo and older ones | A scanner run over the full history, with each hit classified (real, test value, placeholder) |
| 3.4 | Rotation | Secrets known to people who left, unchanged since an older project, or shown in a chat or log | List with age and who has seen each; whether the old value is refused after rotation |
| 3.5 | Shared between environments | Test and production using the same keys for login apps, SMS, push, payments, signing | `scripts/env-compare.py` on the two env files |
| 3.6 | Secrets baked into what is shipped | Container images and packages in a public registry; `.env` copied into an image; build arguments kept in image history; source maps; CI logs and artifacts | Registry visibility of each image; `docker history`; a search of a CI log for secret names |
| 3.7 | Browser keys without limits | Keys that must be public (maps, push, analytics, social login) but are not restricted by site, app or API in the provider's console | The restriction setting for each key |
| 3.8 | Secrets in tools around the code | Assistant and editor configuration, MCP or plugin settings, shell history, database client bookmarks, team chat, tickets, docs | A name-only search of those places on the machine you can check |

## 4. Application

Test access rules with two accounts of each role that you own. Reading and changing are separate tests. `code-vulnerabilities.md` has the search patterns and proofs for each class below; read it before this area.

| # | Item | Look at | Proof |
|---|---|---|---|
| 4.1 | Role guards | Every admin and partner route has a guard | Route list from code with its guard; routes that have none, each explained |
| 4.2 | Reading another account's data | Change the ID in the address or the body: orders, contracts, requests, files, messages, payouts | Attempts with account B against A's records, and without a login; count tried and count refused |
| 4.3 | Changing another account's data | Update, cancel, delete with another account's ID | Same, on test data only. If not done, list it under Not checked |
| 4.4 | Too much data returned | Responses carrying fields the screen doesn't use: other people's phone and address, internal IDs, commission, last login IP, token versions | Field list of real responses compared with what the screen shows |
| 4.5 | One role seeing another's personal data | For example a seller seeing a buyer's contact: when, for which order types, until when | Real responses for each order type and state, compared with the rule the product owner set |
| 4.6 | Rate limits | Login, code sending, code checking (per account and per phone, not only per IP), password reset, forms that cost money (SMS, email, paid APIs) | The limit in code, and a short burst on the test server |
| 4.7 | Passwords and sessions | Hash type and strength, reset links expire and work once, reset signs out other devices, token lifetimes | Code plus one reset tried twice on test |
| 4.8 | File uploads | Type, size and real content checked; where the file lands; private by default | Upload of a renamed non-image on test |
| 4.9 | CORS | Unknown origins refused; `localhost` not allowed on production | A request with a foreign `Origin` header |
| 4.10 | Headers and HTTPS | HTTPS everywhere, HSTS, frame and content-type headers, on every site and the API | Response headers of each host |
| 4.11 | Redirects | A crafted login or return link can't send a user to another site | The link tried with an outside address, in encoded forms too |
| 4.12 | Error responses | No stack traces, queries or paths in errors | A forced error on each app |
| 4.13 | API documentation | Swagger or similar closed on production and on any server with real data | The docs URL on each environment |
| 4.14 | Dependencies | Known holes in packages that run on the server | Audit output, filtered to runtime packages with a real path to exploit |
| 4.15 | Server updates | Pending security updates, pending restart | The package manager's count and the restart flag |
| 4.16 | Unused routes | Test and seed endpoints (`/test-email`, `/seed`), routes no app calls | Route list compared with client calls |
| 4.17 | Injection | Raw SQL, dynamic sort and column names, shell commands, file paths, regexes and spreadsheet exports built from request data | The code line and the query as built for a hostile value; a harmless marker on test |
| 4.18 | Script injection in pages | Raw HTML rendering, rich text and Markdown, user-supplied links; user content shown inside the admin site | The sanitizer and where it runs; a harmless marker saved on test and viewed in Admin |
| 4.19 | Cookies and cross-site requests | `HttpOnly`, `Secure`, `SameSite`, cookie domain; tokens in `localStorage`; a write request from a foreign origin | Login response headers; a write with a foreign `Origin` refused |
| 4.20 | Server fetching user-given URLs | Image proxies, link previews, imports, webhooks set by users | The host allowlist in code; item 2.11 |
| 4.21 | Fields the caller should not set | Role, price, status, owner, balance accepted from the request body; validation that doesn't strip unknown fields | An extra field sent on test and read back |
| 4.22 | Money and promotions | Price and total recomputed on the server; payment amount confirmed for this order; replayed confirmations; coupons, points and stock under two requests at once; refunds after the benefit was used | Changed amount on test; two identical requests at once and the balance read back |
| 4.23 | Account takeover paths | Different answers for existing and unknown accounts; reset link built from the request's host; social account linked by email without proof; email or phone changed without re-authentication | Each flow walked on test |
| 4.24 | Personal responses cached | CDN, proxy or framework caches in front of logged-in pages and APIs; cache keys without the user | `cache-control` and cache-status headers of logged-in responses; two accounts in a row on test |
| 4.25 | Framework advisories | The running versions of the web framework, its server-rendering parts, image and file libraries, against their advisory pages | Lockfile version, deployed commit, advisory read today |
| 4.26 | Tokens | Signing secret strength and separation per environment, pinned algorithm, expiry, a way to end a session; old token after logout and password change | Config, hash comparison, one old token tried |
| 4.27 | Flows without a login | Guest order lookup, unsubscribe and tracking links, public forms: guessable numbers, missing rate limits, data returned for a near-miss | Neighbouring numbers tried on test |
| 4.28 | Failing open | Errors swallowed around permission, signature and payment checks; secrets with default values in code; switches that turn checks off | The `catch` blocks and fallbacks in those paths |
| 4.29 | Websockets and background channels | Login checked on connect and on each event; rooms joined by ID without an owner check | A second account joining the first one's room on test |
| 4.30 | Mobile or WebView app | Secrets in the bundle, JavaScript bridges, deep links, token storage | Section 11 of `code-vulnerabilities.md` |

## 5. Integrations and callbacks

| # | Item | Look at | Proof |
|---|---|---|---|
| 5.1 | Login app redirect lists | Old domains, `localhost`, `http://` addresses, domains that no longer belong to the project | The console's list (screenshot or the owner's copy). A domain pointing at someone else's server is the dangerous case |
| 5.2 | Incoming callbacks | Every webhook or callback carries a secret or signature that the server checks; the secret doesn't end up in logs | Code, and a call without the secret |
| 5.3 | Payments | Amount confirmed with the provider on the server, not trusted from the browser; test or live keys | Code path; which key type is set, by name or prefix only |
| 5.4 | Chat and support widget identity | Whether someone who knows a customer's ID can open that customer's chat; signed IDs; where IDs are visible | The widget's setting and what the site sends. Don't try it on a real customer. Check both the new and the old site before turning verification on |
| 5.5 | Senders | SMS, email, push and messaging keys: who can send as the brand, from which servers and IPs | Provider allowlists and which environments hold the keys |

## 6. Backups and recovery

| # | Item | Look at | Proof |
|---|---|---|---|
| 6.1 | Database backups | How often, where, kept how long, encrypted, last one present; a backup taken before risky work | The newest backup's time and size; a restore tried at least once, on a copy |
| 6.2 | Who can read or delete backups | Cloud users and the server's own role | Rights list. The server should be able to add backups, not read or delete them |
| 6.3 | Uploaded files | Versioning or a second copy for the file bucket | Bucket versioning status |
| 6.4 | Loss window | How much data a restore loses, and whether the owner accepted that | The schedule and the owner's answer |

## 7. Test environment

"Separate" has several meanings. Check each.

| # | Item | Look at | Proof |
|---|---|---|---|
| 7.1 | Data | Real or demo data; a masking script if a production copy is ever loaded; raw import tables left out | Row counts and a look at a few rows |
| 7.2 | Keys | Each secret separate from production: signing, database, cache, login apps, SMS, email, push, payment, tracking | `scripts/env-compare.py` |
| 7.3 | Messages | Can the test server text, email or push real customers? | Which senders are on, and whose phone numbers the data holds |
| 7.4 | Exposure | API docs, admin, debug pages open to everyone; search engines | The URLs from outside |

## 8. Monitoring and signs of misuse

| # | Item | Look at | Proof |
|---|---|---|---|
| 8.1 | Error and uptime alerts | Does anyone learn about a failure, and how | The alert setup, and one test alert |
| 8.2 | Admin action history | Which actions are recorded, and whether the record can name a person (not with a shared account) | The audit table and a sample row |
| 8.3 | Cloud activity | Activity trail and threat alerts on; how long history is kept; sign-in events live in the provider's global region too | Trail status and the newest events, in both regions |
| 8.4 | Sign-ins | Server logins and admin sign-ins matched to known people; failed attempts; large exports | Log lines grouped by source address, with each address matched or marked "not matched to a person" |
| 8.5 | Access to files that were exposed | For any file that was open for a while: requests to it in the CDN or storage logs | Log search, or the plain statement that no such log is kept |
| 8.6 | Logs good enough to investigate | CDN and storage access logs on; retention long enough to answer "who read this, since when"; logs stored where an intruder on the server can't erase them | Logging settings and the oldest line available per log |
| 8.7 | Records of who viewed personal data | Admin views, searches and exports of customer data recorded per person, kept as long as the law asks | The audit rows for one view and one export |

## 9. Developer machines and code host

The breach often starts at a laptop, not the server.

| # | Item | Look at | Proof |
|---|---|---|---|
| 9.1 | Disk encryption and firewall | On every machine holding exports, dumps or production secrets | The OS status command. Other people's machines: Unknown, ask them |
| 9.2 | Local setup pointing at production | Local env files or tunnels to the production database, cache or storage | Host and port names in local env files, names only |
| 9.3 | Copies of production secrets | `.env.production` and similar on laptops; file permissions | Hash comparison with the server's file; modes |
| 9.4 | SSH keys | Passphrase on personal keys; deploys using a person's key instead of a deploy key | Key check and the server login log |
| 9.5 | Code host rights | Each person's rights across repositories; people who left; open sign-up; member list visible without login | The rights list. One account that can write to every repository is one stolen password away from every project |
| 9.6 | Branch protection and deploy path | Main branches need a pull request, no force push; who can trigger a production deploy; what the CI secrets contain | Branch settings; the secret names |
| 9.7 | Automation and AI assistants with production access | Which credentials scripts, bots and coding assistants can reach; whether "read-only" is enforced by the credential or only by instruction; what they may run without a person's yes | The credentials on the machine and the tool's permission settings. An assistant with a superuser database password is a superuser |
| 9.8 | Offboarding as a routine | A written list of every place a person gets access, used when someone leaves | The list, and the last leaver checked against it |

## 10. Supply chain and build

What the project runs is mostly other people's code, installed and built by machines. Settings and commands are in `tools.md`.

| # | Item | Look at | Proof |
|---|---|---|---|
| 10.1 | Known holes in what runs on the server | Audit of runtime dependencies, sorted by whether outside input reaches them | Audit output plus the reasoning for the top few |
| 10.2 | Release-age gate | The package manager refuses versions published in the last few days | The setting and its unit (pnpm counts minutes) |
| 10.3 | Install scripts | Only an allowlist of packages may run scripts at install | The allowlist, each entry understood |
| 10.4 | Locked installs | CI and deploys install from the lockfile only; one lockfile per project; the lockfile is reviewed in pull requests | The install commands in the workflows |
| 10.5 | CI pipeline | Third-party actions pinned to a commit; secrets not exposed to pull requests from outside; build logs without secrets; who can edit workflows | Workflow files and the repository's settings |
| 10.6 | Build runners | Self-hosted runners: what else runs there, whether they build untrusted code, which secrets stay on them between jobs | The runner host and its job history |
| 10.7 | Registries | Images and packages private; tags not overwritten; base images recent and pinned | Registry settings; Dockerfiles |
| 10.8 | A bad package was announced | The lockfile and the deployed build checked against the published list; if matched, every secret on machines that installed it rotated | Exact-string search of each lockfile |
| 10.9 | Deploy integrity | What is live equals a reviewed commit; no hand-edited files on the server; migrations run by the pipeline | The commit on the server compared with the main branch |

## 11. Outside exposure

What a stranger can find without touching anything protected. Method and commands are in `leak-hunting.md`; `scripts/outside-scan.sh` covers 11.2 to 11.5.

| # | Item | Look at | Proof |
|---|---|---|---|
| 11.1 | Every host the project has | Certificate logs, DNS zone, hosts named in code and CI | The host list, each marked live, dead or unknown owner |
| 11.2 | Files left in the web root | `.git`, `.env`, dumps, config files, on every host | Judged by content, not by status code |
| 11.3 | Source maps and secrets in shipped scripts | `.map` files; key patterns and secret-looking names in the bundle | Scan output; each name explained |
| 11.4 | Docs, debug and version banners | API docs at the project's real paths (read them from the code), metrics, server versions in headers | From outside, per environment |
| 11.5 | Headers and cookies | Per host | Scan output |
| 11.6 | Search engines and archives | Indexed staging or admin pages, indexed files, archived URLs with tokens | The searches and their counts; `noindex` on non-public hosts |
| 11.7 | Public code, images and collections | The domain, host names and key names searched on code hosts, package and image registries, shared API collections and docs | Searches run, with dates |
| 11.8 | Mail spoofing | SPF, DKIM, DMARC policy for every domain that sends or could be faked | DNS records |
| 11.9 | Dangling names | Hosts pointing at resources the project no longer owns; old domains in login redirect lists | Each host resolved and matched to an owned resource |
| 11.10 | Known breach lists | Staff and domain accounts in public dumps | The domain search of a breach notification service, run by the domain owner |

## 12. Readiness and law

Raise these as questions with the fact attached; `privacy-law.md` explains what to ask and why. Decisions belong to the data owner and their adviser.

| # | Item | Look at | Proof |
|---|---|---|---|
| 12.1 | Breach plan | Who is called first, who decides, the notification deadline and template, how to rotate every secret quickly, how to take the site offline | The written plan, or the plain statement that there is none |
| 12.2 | Privacy policy matches the system | Every kind of data, every outside recipient and processor, every role that sees another person's data, transfers abroad | The policy read against areas 1 and 2 |
| 12.3 | People abroad or outside the company with access | Developers, support and contractors who can read production data, and from which country | The access list from area 2 with locations |
| 12.4 | What the law says must be encrypted, logged and kept | Compared with 1.2, 8.6 and 8.7 | The gap list, as questions |
| 12.5 | Consent records | Terms, privacy and marketing consent stored with a date and version, including for imported users | Row counts with and without consent |
| 12.6 | Contracts with processors | Hosting, messaging, chat, analytics, the development company itself | The owner's list |

## Coverage against standards

For telling a CTO or client what the check covers. The standards are longer than this table; it shows where each topic is handled here.

| Standard | Topic | Here |
|---|---|---|
| OWASP Top 10:2025 | A01 Broken access control (includes request forgery from the server) | 4.1–4.5, 4.20, 4.27 |
| | A02 Security misconfiguration | 2.6, 2.12, 2.13, 4.9, 4.10, 4.13, 11.4 |
| | A03 Software supply chain failures | 10 (all), 4.14, 4.25 |
| | A04 Cryptographic failures | 1.2, 4.7, 4.26, 3.4 |
| | A05 Injection | 4.17, 4.18 |
| | A06 Insecure design | 4.22, 4.23, 4.6 |
| | A07 Authentication failures | 4.6, 4.7, 4.23, 4.26, 2.8 |
| | A08 Software or data integrity failures | 10.4, 10.5, 10.9, 5.2 |
| | A09 Logging and alerting failures | 8 (all) |
| | A10 Mishandling of exceptional conditions | 4.12, 4.28 |
| OWASP API Security Top 10 (2023) | API1 object-level, API3 property-level, API5 function-level authorization | 4.2–4.5, 4.21, 4.1 |
| | API2 authentication, API4 resource consumption, API6 sensitive business flows | 4.7, 4.26, 4.6, 4.22 |
| | API7 server-side request forgery, API8 misconfiguration | 4.20, 4.9–4.13 |
| | API9 inventory (old and undocumented endpoints), API10 unsafe use of other APIs | 4.16, 11.1, 5.2, 5.3 |
| OWASP ASVS 5.0 | Use it as the deeper list for one area (17 chapters: encoding, validation and business logic, frontend, API, files, authentication, sessions, authorization, tokens, OAuth, cryptography, communication, configuration, data protection, coding, logging, WebRTC) | Area 4 and `code-vulnerabilities.md` |
| OWASP Web Security Testing Guide | Test techniques, when a class needs more than the proof listed here | `code-vulnerabilities.md` |
| CIS Foundations Benchmark for the cloud provider | Account, logging, network and storage settings | Areas 2, 6, 8; run a benchmark tool (see `tools.md`) for the full list |
| Local personal data law | Encryption, access records, transfers, breach deadlines | Area 12 and `privacy-law.md` |
