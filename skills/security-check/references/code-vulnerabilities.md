# Finding vulnerabilities in the code

How to hunt for holes in a project's source, by class. Each class has: where it hides, how to search, and what counts as proof. Search patterns are written for TypeScript/JavaScript (NestJS, Express, Next.js, React, TypeORM, Prisma) because that is the usual stack; the idea carries to any language.

A grep hit is a lead, not a finding. A finding needs the path from something an attacker controls to something that matters, and, where it is safe, a try on the test server.

Contents: [Method](#method) · [1 Access control](#1-access-control) · [2 Injection](#2-injection) · [3 Browser-side](#3-browser-side-xss-csrf-clickjacking) · [4 Login, sessions, tokens](#4-login-sessions-tokens) · [5 Server-side requests and files](#5-server-side-requests-and-files) · [6 Business logic and money](#6-business-logic-and-money) · [7 Data returned and cached](#7-data-returned-and-cached) · [8 Errors and failing open](#8-errors-and-failing-open) · [9 Configuration in code](#9-configuration-in-code) · [10 Framework and package advisories](#10-framework-and-package-advisories) · [11 Mobile and WebView apps](#11-mobile-and-webview-apps) · [12 AI features](#12-ai-features)

## Method

1. **List the entry points.** Every route, webhook, callback, queue consumer, scheduled job that reads outside data, websocket event, file upload, and server action. Count them; the count goes in the report. For NestJS: `grep -rnE '@(Get|Post|Put|Patch|Delete|All|MessagePattern|SubscribeMessage)\(' src`. For Next.js: `app/**/route.ts`, `pages/api/**`, and every file with `'use server'`.
2. **For each entry point answer four questions**: who may call it (nobody checked, any login, a role, the owner)? What does it take from the caller (ID, body fields, file, URL, header)? What does it touch (which rows, files, outside services, money)? What does it return?
3. **Rank by what is behind it**, and read the risky ones fully: anything taking an ID, money or status, a file, a URL, HTML, or a role.
4. **Follow the data, not the file.** From the controller through the service to the query and the response mapper. Most holes sit in the service that "assumes the controller checked".
5. **Look at the newest code and the oddest code first**: features added in a hurry, endpoints for a migration or an import, anything named `test`, `temp`, `debug`, `internal`, `legacy`, `seed`, and anything with `@Public()` or a skipped guard.
6. **Try the top suspects on the test server** with two accounts per role.

With many entry points, split them by module across parallel subagents and ask each for a table: route, who may call, what it takes, what it touches, suspect or not, with file and line.

## 1. Access control

The most common real hole (OWASP Top 10:2025 A01; API Top 10 2023 API1, API3, API5).

| Hole | Where it hides | Search | Proof |
|---|---|---|---|
| Object-level: reading or changing another account's record by its ID | Services that load by `id` alone | `findOne({ where: { id` / `findOneBy({ id` / `findUnique({ where: { id` without the owner in the same query; `:id` routes whose service never uses the current user | Account B opens A's record on the test server. Check read, update, delete, and child records (order → items → files) |
| Function-level: a normal user calling an admin or partner function | Controllers missing a guard, guards applied per method and forgotten on one | Controllers under admin or seller paths without `@UseGuards` / `@Roles`; `@Public()`; routes registered outside the guarded module | Call it with a customer login and without a login |
| Property-level, write: mass assignment | Bodies saved straight to the database | `...body`, `...dto`, `Object.assign(entity, dto)`, `repository.save(dto)`, `update(id, body)`, `@Body() body: any`; DTOs that include `role`, `status`, `price`, `userId`, `sellerId`, `isAdmin`, `balance`, `verified` | Send an extra field (`role`, `price`, `userId`) and read the record back. In NestJS the global `ValidationPipe` needs `whitelist: true` (and ideally `forbidNonWhitelisted`); without it extra fields pass through |
| Property-level, read: fields the caller should not see | Entities returned whole | `return user`, `return this.repo.find`, relations loaded with `relations: [...]` or `include:` that drag in another person's profile | Real response compared with the screen |
| Access by a link | Signed links, share links, reset and invite tokens, guest order lookups | Token generation with `Math.random`, short or sequential codes, no expiry, lookups by order number plus something guessable | Token length and source of randomness; try a neighbouring number |
| Files | Download endpoints and storage keys | Routes that take a file key or path and read storage without checking the owner; public buckets | Account B asks for A's file key |
| Tenant mix-ups | Partner or seller data filtered in the frontend only | List endpoints with a `sellerId` or `shopId` taken from the query instead of the login | Change the ID in the query |
| State | Actions allowed in the wrong state | Cancel, refund, confirm, approve handlers that don't check the current status or who may move it | Repeat the action; do it out of order |

## 2. Injection

OWASP Top 10:2025 A05. ORMs remove most of it and leave it exactly where someone stepped outside the ORM.

| Hole | Search | Safe form |
|---|---|---|
| SQL | `.query(` with a template string or `+`; `` `...${ `` inside `createQueryBuilder().where(` / `.andWhere(` / `.orderBy(`; `$queryRawUnsafe`, `$executeRawUnsafe`; `Raw(`; `sequelize.literal(` | Bound parameters (`:name` with a params object, `$1`). **Sort and column names can't be bound**: they need an allowlist. `orderBy(req.query.sort)` is the classic leftover |
| NoSQL / query objects | Request values passed as objects into `find(` (`{ "$ne": null }`) | Force types in the DTO |
| OS command | `exec(`, `execSync(`, `spawn(` with `shell: true`, backticks in scripts fed by user data (file names, URLs for image or video tools) | `execFile` with an argument array, never a shell string |
| Path | `path.join(`, `fs.readFile(`, `createReadStream(`, `sendFile(`, `res.download(` with request data; zip extraction | Resolve, then check the result stays inside the base folder; reject `..` and encoded forms |
| Template and code | `eval(`, `new Function(`, `vm.run`, server-side template rendering of user text | Don't |
| Header and log | User text into `Location`, `Set-Cookie`, email headers, log lines | Strip line breaks |
| Spreadsheet formulas | Exports to CSV or Excel containing user text starting with `=`, `+`, `-`, `@` | Prefix with `'`. The victim is the admin who opens the export |
| Regex | User input in `new RegExp(`; nested quantifiers on user text | Escape or bound the length |

Proof: the query or command as it would be built for a hostile value, from reading the code; then a harmless marker value on the test server (`'` producing a database error, a sort value that is not a column). Don't run destructive payloads anywhere.

## 3. Browser-side: XSS, CSRF, clickjacking

| Hole | Search | Notes |
|---|---|---|
| Stored and reflected XSS | `dangerouslySetInnerHTML`, `innerHTML`, `v-html`, `document.write`, `insertAdjacentHTML`; rich-text and Markdown renderers; `href={userValue}` (a `javascript:` URL); user content rendered in the **admin** site | React escapes text by default; the holes are raw HTML, URLs, and editors. An XSS in Admin is the dangerous one: it runs with staff rights. Check the sanitizer (allowlist of tags, links limited to http/https) and where it runs (on save or on display) |
| Tokens reachable by scripts | `localStorage.setItem(` / `sessionStorage` holding access or refresh tokens | Any XSS then steals the session. Prefer `HttpOnly` cookies |
| Cookie flags | Where cookies are set: `httpOnly`, `secure`, `sameSite`, `domain` | `curl -sI` on the login response shows the flags. A cookie on the parent domain is sent to every subdomain, including a forgotten one |
| CSRF | Cookie-based login plus state-changing routes; `SameSite=None`; GET routes that change data; CORS with credentials | With cookies, something must stop a foreign site's form: `SameSite=Lax` or stricter, an `Origin` check on every write, or a token. Test: a write request with a foreign `Origin` header must be refused |
| Clickjacking | Missing `X-Frame-Options` / `frame-ancestors` on pages with actions | Header check |
| Third-party scripts | Script tags and tag managers on login, payment and password reset pages | A reset token in the URL leaks to every third-party script and through `Referer`. Reset pages should load no outside scripts and set `Referrer-Policy: no-referrer` |
| postMessage | `addEventListener('message'` without an origin check; `postMessage(data, '*')` | Used by payment and login popups |
| Open redirect | `redirect(`, `router.push(`, `window.location =` with a query value; `returnUrl`, `next`, `redirect_uri` | Allow only same-site paths; test `//host`, `/\host`, `https:%2F%2Fhost` |

## 4. Login, sessions, tokens

OWASP Top 10:2025 A07, A04.

| Hole | Search or look at | Proof |
|---|---|---|
| Weak signing | JWT secret length and source, `algorithms` not pinned, `ignoreExpiration`, the same secret for access and refresh or for test and production | Config and hash comparison between environments |
| No way to end a session | Logout that only deletes the cookie; no token version or denylist; password change that keeps other sessions | Use an old token after logout and after a password change |
| Guessable codes | Login and reset codes: length, lifetime, attempt limit **per account or phone**, reuse | Wrong codes in a row on the test server; a second use of a good code |
| Account enumeration | Different answers for "no such user" and "wrong password" on login, signup, reset, "find my ID" | Compare the two responses and their timing |
| Reset flow | Reset link built from the `Host` header; token in a GET URL that gets logged; token not single-use; reset doesn't sign out devices | Request a reset with a changed `Host` header on test; read the mail's link |
| Social login linking | Linking a social account to an existing account by email without proof of ownership; unverified emails from the provider; `state` not checked; redirect list too wide | Code path for "email already exists"; the provider console's redirect list |
| Identity change | Changing email or phone without re-entering the password or confirming the new one; the old address not told | Flow on test |
| Password storage | Hash function and cost; passwords or codes written to logs; passwords returned in any response | Code plus one stored row's hash prefix |
| Admin login | Same login endpoint as customers, role decided by a field the client can send, no second factor, long sessions | Code |
| Machine credentials | API keys for partners or internal jobs: stored hashed, scoped, revocable | Code |

## 5. Server-side requests and files

| Hole | Search | Proof |
|---|---|---|
| SSRF: the server fetches a URL the user gave (API Top 10 API7) | `fetch(`, `axios.get(`, `got(`, `http.get(` with a URL from a request, a database field users can edit, or a webhook setting; image proxies and optimizers (`remotePatterns`), link previews, "import from URL", PDF renderers | The target must be an allowlist of hosts. On cloud servers the prize is the metadata address (`169.254.169.254`): check the instance requires IMDSv2 (see `proof-recipes.md`). Test with a URL to a server you control, on test only |
| Upload: content | Checks by extension or client-sent MIME only; SVG and HTML accepted (they run scripts when opened from your domain); no size or count limit; image libraries fed raw input | Upload a renamed HTML file on test; where is it served from, and with which `Content-Type` and `Content-Disposition`? User files should come from a separate domain or be forced to download |
| Upload: place | Key or file name taken from the client; private files written to the public folder; no owner recorded | Read the key builder |
| Download | Presigned links with long lifetimes, sent by email or logged; links that work after access is revoked | The expiry in code |
| Hidden data | EXIF location in photos, author in PDFs, kept when files become public | One uploaded file inspected. Strip on upload |
| Archives | Zip handling: path traversal on extract, zip bombs | Code |
| Parsers | XML with external entities, YAML `load`, `JSON.parse` on huge bodies without a limit | Body size limits in the server config |

## 6. Business logic and money

Scanners don't find these (API Top 10 API6). Read the flow as someone who wants something for free.

| Question | Where |
|---|---|
| Does the server recompute the price, discount, shipping fee and total, or trust the amount sent by the browser? Is the paid amount confirmed with the payment provider for **this** order and amount? | Checkout and payment confirmation |
| Can the same payment confirmation be replayed for a second order? Is confirmation idempotent? | Payment confirmation, webhooks |
| Negative or zero quantity, fractional amounts, huge numbers, another currency | Cart, order, refund |
| Can a coupon, points or stored credit be used twice by sending two requests at once? Is the balance check and the deduction in one transaction with a row lock or a conditional update? | Coupons, points, credit, stock. `findOne` then `save` without a lock is the pattern |
| Refund or cancel after the benefit was taken (points kept, coupon returned twice, item already shipped) | Cancel and refund |
| Can a user approve their own request, review their own item, or set their own commission or payout account without a second check? | Approval flows |
| Payout: can the payout account be changed just before a payout, and is the owner told? | Settlement |
| Limits per person enforced by the server (one coupon per account, one free item) or only by the screen? New accounts made in bulk to repeat a signup reward? | Promotions, signup |
| Actions that cost money per call: SMS, email, paid search or AI APIs, shipping labels. Who can trigger them and how often? | Rate limits (API4) |
| Scheduled jobs: what happens if one runs twice or two servers run it? | Cron |

Proof for races: two identical requests fired together on the test server, and the balance read back. For price: a changed amount in the request, and what the server and the provider recorded.

## 7. Data returned and cached

| Hole | Search or look at | Proof |
|---|---|---|
| Whole records returned | Controllers returning entities; serializers by denylist instead of allowlist | Response fields compared with the screen |
| Personal data in lists and public pages | Public list endpoints that include user IDs, emails, phones in author or reviewer objects | The public response |
| IDs that help the next attack | Sequential numeric IDs for users and orders in public responses | Use random IDs for anything public |
| **Personal responses cached and served to someone else** | CDN or reverse-proxy caching in front of the API or pages; `Cache-Control` on logged-in responses; cache keys that ignore the cookie; framework caches (`fetch` cache, `unstable_cache`, `'use cache'`, ISR, `revalidate`) wrapped around per-user data; in-memory caches keyed without the user | Response headers of a logged-in page and API call (`cache-control`, `age`, `x-cache`, `cf-cache-status`). Logged-in data should be `private, no-store`. Then two accounts on test, one after the other, same URL |
| Web cache deception | A CDN rule caching by extension (`.css`, `.jpg`) while the app ignores the extra path: `/my/orders/x.css` returns the orders page and gets cached | Request the personal page with a fake static suffix while logged in, then without a login, on test |
| Server components and props | Data passed from server to client components or in page props: the whole object is in the page source even if the screen shows two fields | View source of a logged-in page; search for a field the screen doesn't show |
| Data in URLs | Emails, phones, tokens in query strings: they land in logs, analytics, browser history and `Referer` | Route definitions and analytics page views |
| Shared state | Module-level variables or singletons holding "the current user" in a server that handles many requests | Code |
| Search and autocomplete | Admin-style search reachable by customers; search that matches on hidden fields (search by phone returns a name) | Call it as a customer |
| Debug and docs | Swagger, GraphQL introspection, `/metrics`, `/health` with details, stack traces | From outside, on every environment |

## 8. Errors and failing open

OWASP Top 10:2025 A10.

- `catch` blocks that swallow an error and continue: a failed permission lookup, signature check or payment confirmation that falls through to "allowed". Search `catch {` / `catch (e) {}` / `.catch(() =>` near auth, payment and webhook code.
- Checks that return `true` on timeout or when a setting is missing (`if (!secret) return true`, `process.env.X || 'default'` for a secret).
- Feature flags and environment switches that turn checks off (`if (isDev)`, `SKIP_AUTH`, `DISABLE_*`), and whether production could run with them.
- Partial failures in multi-step money flows: paid but order not created, refunded twice, points deducted and order failed. Is there a transaction or a repair job?
- Error text returned to the client: database errors, file paths, stack traces.
- Unhandled promise rejections and crashes that a single bad request can cause (availability).

## 9. Configuration in code

OWASP Top 10:2025 A02.

- CORS: `origin: true`, `origin: '*'` with credentials, regexes that match more than meant (`/example\.com$/` matches `evilexample.com`), `localhost` in production.
- Security headers middleware present on every app; `x-powered-by` off.
- Body size limits, upload limits, request timeouts, rate limit storage shared across servers (a per-process limiter does nothing behind two instances).
- Trust proxy: rate limits and logs using the real client IP, and not trusting `X-Forwarded-For` from anyone.
- Default accounts, seed scripts runnable against production, test endpoints (`/test-*`, `/seed`, `/debug`) registered in production builds.
- Secrets with fallbacks in code (`process.env.JWT_SECRET ?? 'secret'`).
- Production source maps published; verbose logging of request bodies.
- Database: migrations run with a superuser, `synchronize: true` in production.

## 10. Framework and package advisories

A known hole in the framework beats every code review (OWASP Top 10:2025 A03). Check the **running** version, not the one in `package.json`:

1. Resolved versions from the lockfile (`grep -nE "^  '?(next|react|react-dom|express|@nestjs/core)@" pnpm-lock.yaml`), then the version actually deployed (the commit on the server or in the image).
2. The framework's own advisory pages, read fresh each time because they change monthly: GitHub Security Advisories of the framework's repository, its release notes, and the database behind `pnpm audit` / `osv-scanner`.
3. Whether the vulnerable feature is used. Still upgrade; "not used" is how it gets forgotten.

Known patterns worth a look on every check, with the caveat that fixed versions must be read from the advisory itself:

- **React Server Components and Next.js**: several critical remote-code-execution and auth-bypass advisories in 2025 and 2026 (the December 2025 RSC deserialization hole; the March 2025 middleware bypass; a May 2026 batch of 13 covering middleware and proxy bypass, SSRF and cache poisoning; an October 2026 RSC hole, GHSA-xqc2-xf4c-x3h3, reported fixed in Next.js 16.4.1 and 15.5.28 and in `react-server-dom-*` 19.0.9 / 19.1.10 / 19.2.9 / 19.3.1). Lesson: don't let middleware be the only place a login is checked; check again where the data is read.
- **Image and file libraries** (`sharp`, image optimizers, PDF and video tools): they parse hostile input.
- **Auth libraries, JWT libraries, ORMs, body parsers, websocket libraries, mail libraries**: the ones on the request path.
- **Supply chain attacks on the package registry**: waves of hijacked packages that steal tokens on install (the Shai-Hulud family since late 2025, with new waves in 2026). See `tools.md` for the settings that blunt them and how to check a lockfile against a published list.

## 11. Mobile and WebView apps

- Secrets and private API addresses inside the app bundle (anyone can unpack it).
- WebView: which sites may load, JavaScript bridges exposed to any loaded page, file access from web content, mixed content.
- Deep links and universal links that carry tokens or trigger actions without confirmation.
- Tokens stored outside the secure storage; screenshots and app-switcher previews of sensitive screens; logs.
- Push: personal data in notification payloads (visible on a locked screen and to the push provider).
- Certificate checks not disabled in release builds.

## 12. AI features

If the product calls a language model:

- Prompt injection: user or web content that reaches the model can try to change its instructions. What tools and data can the model reach? Treat its output as untrusted input (it can carry HTML, links, SQL).
- Personal data sent to the model provider: which fields, under what agreement, and is it in the privacy policy?
- Cost abuse: who can trigger calls, and the limit.
- Keys for the model provider kept on the server only.

The same applies to the team's own AI coding assistants and automation: which production credentials they can reach, and whether a read-only rule is enforced by the credential or only by instruction.
