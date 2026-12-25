# riosecu

Security skills for coding agents (Claude Code, Codex and other agents that load `SKILL.md` folders).

## security-check

A skill that makes an agent check the security of a running project the way a careful engineer would: read-only, with proof for every statement, and honest about what it could not see.

It does three jobs:

| Job | You give it | You get |
|---|---|---|
| **Check** | "check security", or an area ("the file bucket", "after someone left the team") | Each checklist item as OK / Issue / Unknown with evidence, a dated report, an updated status file |
| **Verify** | A security report, a manager's summary, a "done" list | Each claim as confirmed, wrong, out of date or rounded up, plus a corrections message ready to send |
| **Confirm a fix** | "I fixed X" | Proof on the live system that the hole is closed, the old way in is refused, and nothing else broke |

What it covers, in twelve areas: where personal data lives, who can get in, secrets, the application (access control, injection, sessions, money flows, caching), integrations and callbacks, backups, the test environment, monitoring, developer machines and the code host, supply chain and build, what a stranger sees from outside, and readiness for a breach and personal-data law.

### How it behaves

- **Read-only.** It changes no settings, deletes nothing and rotates nothing. Fixes are proposed with an owner and a date; each one needs your yes.
- **Light on production.** No heavy database queries, no attack-style scanners. Those run on a test environment, with your yes.
- **Never shows a secret.** Secrets are compared by hash and recorded by name and location only.
- **Only your own systems.** Third-party services are checked through your account in their console, never scanned.
- **Every statement carries its proof**, the time it was checked and where it was checked from. What it could not see is reported as Unknown, and every report ends with a "Not checked" section.
- **Reports stay private.** They are written to a folder Git ignores, because a list of open weaknesses is itself sensitive.

### What is in the folder

```
skills/security-check/
├── SKILL.md                       the workflow and ground rules
├── references/
│   ├── checklist.md               the items, in twelve areas, with what counts as proof
│   ├── code-vulnerabilities.md    hunting holes in source code, by class
│   ├── leak-hunting.md            finding data and secrets where they should not be
│   ├── tools.md                   scanners, which are safe on production, supply-chain settings
│   ├── privacy-law.md             legal questions to raise (South Korea, Vietnam, EU in brief)
│   ├── proof-recipes.md           read-only commands and what each one proves
│   └── output-format.md           report, status ledger and message formats
├── scripts/
│   ├── outside-scan.sh            a passive look at a host as a stranger sees it
│   ├── probe-links.sh             does a private path open without a login, in any link form?
│   └── env-compare.py             which secrets do two environments share? (by hash)
└── assets/                        starting files for a project's security profile and status ledger
```

The scripts need only `bash`, `curl` and Python 3. They send anonymous GET requests or read local files, and change nothing.

### Install

Clone the repo, then link the skill folder into your agent's skills directory.

```bash
git clone https://github.com/thongkhoav/riosecu.git ~/riosecu
```

```bash
ln -s ~/riosecu/skills/security-check ~/.claude/skills/security-check
```

For Codex, link it into `~/.codex/skills/` the same way. To use it in one project only, link or copy it into that project's `.claude/skills/`.

### Use

Ask in plain words. Examples:

- "Check the security of this project before launch."
- "Here is the security summary our PM wrote. Is it right? Give me the corrections to send back."
- "I closed the database port yesterday. Confirm it."
- "A developer left the team last week. What can they still reach?"
- "Is there anything on our site a stranger can read that they shouldn't?"

On the first run in a project the skill creates two files in a Git-ignored notes folder: a **security profile** (environments, where personal data lives, the exact command that proves each important fact, traps) and a **status ledger** (every item ever found, its status, and when it was last checked). Later runs start from those, so a re-check takes minutes.

### Limits

- This is a structured self-check, not a penetration test and not a certification. A clean result means "nothing found in what was checked", and the report says what was not checked.
- Use it only on systems you own or are authorized to test.
- `references/privacy-law.md` lists questions to take to a legal adviser. It is not legal advice, and laws change: confirm deadlines and thresholds against the current text.
- Version numbers of advisories quoted in the references go stale. Read the framework's own advisory page each time.

### Based on

OWASP Top 10:2025, the OWASP API Security Top 10 (2023), OWASP ASVS 5.0, the OWASP Web Security Testing Guide, and the CIS Foundations Benchmarks, reduced to what a small team can actually check, plus lessons from real reviews.

## License

MIT. See [LICENSE](LICENSE).
