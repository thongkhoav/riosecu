# Finding data leaks

A leak is personal data or a secret sitting somewhere it can be reached by someone who should not reach it. Most leaks are not break-ins: they are a file left in a web folder, a field too many in a response, a log line, a copy on a laptop, a setting in someone else's console.

Hunt in three passes: what an outsider can see (no login), what a logged-in user can see beyond their own data, and where the data flows inside and out of the system. Everything here is passive or light and only touches systems the project owns. Looking at third parties is limited to public search and the project's own account on them.

Contents: [Pass 1: from outside](#pass-1-from-outside-no-login) · [Pass 2: as a logged-in user](#pass-2-as-a-logged-in-user) · [Pass 3: follow the data](#pass-3-follow-the-data) · [Was it already taken?](#was-it-already-taken) · [When you find real exposed data](#when-you-find-real-exposed-data)

## Pass 1: from outside, no login

`scripts/outside-scan.sh <host> [<host> ...]` runs the first five rows for each host in about a minute. Run it on every site and API of every environment, including the forgotten ones.

| What | How | A hit means |
|---|---|---|
| **Find every host first** | Certificate logs: `curl -s 'https://crt.sh/?q=%25.<domain>&output=json' \| jq -r '.[].name_value' \| sort -u`. DNS zone export from the DNS provider. Old hosts in code, CI and docs: `grep -rhoE '[a-z0-9.-]+\.<domain>' . \| sort -u` | Staging, old admin, test and preview sites nobody remembers. Each is a site to check. A name that points at a server the project no longer owns can be taken over |
| Files left in the web root | Request `/.git/HEAD`, `/.git/config`, `/.env`, `/.env.production`, `/.env.local`, `/config.json`, `/backup.sql`, `/dump.sql`, `/db.sqlite`, `/.DS_Store`, `/.npmrc`, `/docker-compose.yml`, `/package.json`, `/phpinfo.php`, `/server-status`, `/.well-known/security.txt`. **Check the body, not the status**: single-page apps answer 200 with `index.html` for every path. `.git/HEAD` must start with `ref:`; `.env` must have `NAME=value` lines | A readable `.git` gives the whole source and history. A readable `.env` is every secret |
| Source maps | For each script on the page, request the same URL plus `.map`, and look for `sourceMappingURL` at the end of the script | The original source, comments, internal API paths and sometimes keys, for anyone |
| Secrets in the shipped JavaScript | Download the page's scripts and search them: `grep -oE '(sk_live|sk_test|AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{35}|ghp_[A-Za-z0-9]{36}|xox[baprs]-[A-Za-z0-9-]+|-----BEGIN [A-Z ]*PRIVATE KEY|eyJ[A-Za-z0-9_-]{20,}\.eyJ)'`, and for names ending in `SECRET`, `PRIVATE`, `PASSWORD`, `TOKEN` | Anything in the bundle is public. Keys meant for the browser (maps, push, analytics) should still be restricted by site or app in the provider's console |
| Headers, cookies, docs | Security headers, `Set-Cookie` flags, `Server` and `X-Powered-By` versions, `/docs`, `/api-docs`, `/swagger-json`, `/graphql` introspection, `/metrics`, `/actuator` | Version banners tell an attacker which advisory to try |
| Pages and APIs open without a login | From the route list, call every route that should need a login, without one. List what answers 200 | An "internal" list, export or search endpoint |
| Listable storage | The bucket's own address and the CDN root; common folder names with a trailing slash | A file listing |
| Search engines | `site:<domain>` with `inurl:admin`, `filetype:pdf`, `filetype:xlsx`, `filetype:csv`, `"password"`; the same for staging hosts. Check `robots.txt` (it also lists what the owner wanted hidden) and that staging sends `noindex` | Indexed exports, admin pages, staging copies of real data |
| Old copies | `https://web.archive.org/cdx/search/cdx?url=<domain>/*&output=txt&fl=original&collapse=urlkey&limit=2000` | Old URLs that carried tokens, emails or IDs in the query; old files that are still on the server |
| Public code and packages | Search GitHub, GitLab and npm for the domain, internal host names, bucket names, and distinctive key names. Check that the organisation's repositories, container images and packages are private (registry page of each image; `docker manifest inspect` without a login) | A fork, a personal backup repo, a public image with the build's `.env` baked in, a published package with a config file |
| Public collections | Postman public workspaces, shared API docs, public Notion or Google Docs pages, public Trello or Jira boards, paste sites, public chat invites: search each for the domain | Requests saved with live tokens, onboarding docs with passwords |
| Email spoofing | `dig +short TXT <domain>` (SPF), `dig +short TXT _dmarc.<domain>`, DKIM selector of the mail provider | Without SPF, DKIM and a DMARC policy of `quarantine` or `reject`, anyone can send mail as the brand to its customers |
| Dangling DNS | For each host from row 1: does it resolve, and to a service the project still owns (a deleted bucket, app, or cloud IP that was released)? | Subdomain takeover: someone else serves content, and receives cookies, on your name |
| Old login redirect addresses | Redirect lists of every social login and payment app: old domains, `localhost`, `http://` | A login code delivered to a host the project no longer controls |
| Breach lists | The domain search of a breach notification service (it needs proof of domain ownership) | Staff or customer accounts already in known dumps; reused passwords |

## Pass 2: as a logged-in user

With your own test accounts, one per role, plus a second of each.

| What | How |
|---|---|
| Another account's records | Swap IDs in every URL and body: see `code-vulnerabilities.md` section 1 |
| Fields beyond the screen | Open the browser's network tab on every screen and read the raw responses. List fields the screen does not show: other people's phone, email, address, birth date, internal notes, margins, IDs of staff |
| Lists that reveal other users | Reviews, comments, Q&A, rankings, "who bought", chat participants: do they carry real names, IDs, emails, phone fragments? Is masking done on the server or only on the screen? |
| Search and filters | Search by another person's phone, email or order number; filters that accept fields the screen doesn't offer; sort by a hidden field |
| Exports and downloads | CSV, PDF, invoice, receipt, contract and label downloads: whose data can each role export, and is each export recorded? |
| Counting | Sequential IDs let anyone count customers and orders and walk through them |
| One role seeing another's personal data | Partner, seller, courier, support roles: exactly which fields, for which records, until when. Compare with the rule the product owner set and with the privacy policy |
| Page source | View source and the framework's data payloads on a logged-in page: whole objects passed to the browser |
| Shared caches | The same personal URL from a second account and from no account right after: see `code-vulnerabilities.md` section 7 |
| Notifications | Emails, SMS, push and chat messages: what personal data they carry, whether links in them log the reader in or expose a token, and who else receives a copy |

## Pass 3: follow the data

For each kind of personal data (contact details, addresses, IDs and licenses, bank accounts, photos, messages, payment records), list every place it lands. The map from `checklist.md` area 1 is the start; this pass looks for the places nobody listed.

| Place | Look for |
|---|---|
| Application and web server logs | Request bodies, query strings, tokens, codes, emails, phones. Who can read the logs, how long they live, where they are shipped |
| Error tracking and monitoring | Events carrying request bodies, cookies, headers, user objects. Session replay tools recording form fields |
| Analytics and ad pixels | Emails, phones, order contents or names in page URLs, page titles and event properties sent to analytics or ad platforms |
| Chat and support tools | Profile fields pushed to the widget; what agents and the lowest role can export; whether identity is verified |
| Messaging providers | Message bodies and recipient lists kept by the SMS, email and push providers; who can sign in there |
| Queues, caches and search indexes | Personal data in Redis keys, job payloads, search indexes, each with its own access rules and no expiry |
| Backups and snapshots | Every copy of the database: where, who can read it, how long, encrypted, and whether deleted users stay in them |
| Exports and reports | Files made by admins and scripts: where they are saved, mailed and uploaded afterwards |
| Developer machines and drives | Dumps, exports, screenshots, `.env` copies, database tool histories, downloads folders, shared drives, chat attachments |
| Test and staging | Copies of production data, unmasked; test servers that can message real customers |
| Old systems | The previous platform, its file storage, its admin accounts, its integrations still running |
| Tickets, docs and chat | Customer data and passwords pasted into tickets, wikis, pull requests, team chat. Screenshots with real data in docs and demo videos |
| CI | Secrets echoed in build logs, artifacts kept with `.env` or dumps inside, logs readable by everyone in the organisation |
| AI tools | Customer data pasted into or read by assistants and their logs; credentials in assistant or tool configuration files |
| Vendors and contractors | Who outside the company receives data (processors, couriers, partners, freelancers), under what agreement, and whether the privacy policy says so |
| Deleted and withdrawn users | What remains after an account is closed: rows, files, logs, backups, third-party copies |

For secrets, the same pass: every place a secret is written down (env files, CI, laptops, chat, docs, images, shell history, assistant config), who can read each, and whether it was rotated after anyone with access left.

## Was it already taken?

For every exposure that was open for some time, try to answer before closing it:

1. **Since when?** The commit, deploy, upload or setting change that opened it.
2. **Which logs cover that period?** CDN and storage access logs, web server logs, application logs, cloud activity logs. If none: say so. Turn logging on now for next time.
3. **Who touched it?** Requests to the exposed path grouped by address and user agent; volume per address (one address reading thousands of files is collection; a search engine bot means it is indexed and cached elsewhere).
4. **Is a copy still out there?** Search engine caches, web archives, the CDN's cache, forks.
5. **Write the honest sentence**: "No request to these files from outside our own addresses in the CDN log, which we keep from <date>. Before that there is no record." Never "nobody accessed it".

## When you find real exposed data

- Stop at the minimum proof: the status code, the size, the file name, one field name. Don't download, open or keep real customers' files or records to "confirm". If you already have, say so and delete it.
- Tell the user at once, before the rest of the check: what, since when if known, how reachable.
- Don't change or delete anything, including logs: the record of who accessed it is evidence, and closing the hole is the owner's decision.
- Note the time you found it. Breach-notification clocks in many laws start when the organisation becomes aware (see `privacy-law.md`). Whether this is a reportable breach is a question for the data owner and their legal adviser, raised the same day, not a conclusion to write yourself.
