# Output formats

All files go in the project's ignored notes folder (check with `git check-ignore`). Plain words: a PM should be able to read the report without asking what a term means.

## Ledger: `security-status.md`

One row per item, forever. Update rows, don't delete them.

```markdown
| ID | Item | Status | Evidence | Last checked | Owner | Target / done |
|---|---|---|---|---|---|---|
| A-03 | Database port open to 3 office addresses | Fixed | Rules removed; connection from an outside network refused | 3/14 16:10 UTC, from a phone hotspot | Dev | Done 3/14 |
| D-02 | Export drive not encrypted | Open | Holds the full member export incl. bank accounts and licenses | 3/14, owner's statement | Dev | 3/18 |
| P-04 | Support chat can be opened with a guessed member ID | Open, waiting | Code fix live 3/14; the chat provider's verification setting stays off until the old site is retired, because it breaks chat there | 3/14 | Dev | At the site switch |
| A-16 | Member lists of third-party consoles | Unknown | Not visible to us | never | PM | 3/31 |
```

- **Status**: `Open`, `Open, waiting` (blocked on an event, say which), `Fixed` (confirmed live), `Fix not confirmed` (done but not tested live), `Accepted` (known issue, who accepted it and until when), `Unknown`, `Not applicable`.
- **Target**: when a target date has passed and the item is still open, write `<date>, missed`. Don't quietly move the date.
- **Evidence** names the proof used (the command or test), so the next check can repeat it. When an item has several parts and only some were re-checked, say which: "login apps: 3/16; SMS and push keys: 3/12".
- **Last checked** has the date, time with timezone for anything that changes fast, and where it was checked from. "never" is a valid value.
- IDs keep their letter by area (the legend is at the top of the status file) and never get reused.
- A row that was only read from the ledger today keeps its old date.

## Check report: `<date>-security-check.md`

```markdown
# <Project> security check, <date>

Checked read-only on <systems>, from <where>. Nothing was changed. Scope: <full / areas>.
Contains details of open weaknesses: share only with <who>.

## Summary
- <n> items checked: <n> OK, <n> issues (<n> serious), <n> unknown.
- Serious: <one line each, what an outsider could reach>.
- Signs of misuse: <what was looked at, from which date, and the result>.

## Findings
### <Area>
| Item | Status | Detail | Fix, owner, target |
|---|---|---|---|
| Private files | **Issue** | Contract PDFs open without a login for anyone who has the link. Tested from outside: 18 of 18 open. File names are random and the folder can't be listed. All 18 belong to test accounts | Block the folder at the CDN. Dev, 3/14 |

## Fix plan
Grouped by date. Mark each step that changes production and needs an OK.

## Decisions needed
One line per decision, with who decides and a recommendation.

## Not checked
What could not be seen, what was left out on purpose, and who could check it.
```

Detail cells follow one order: what is wrong, how it was tested with the count, what lowers or raises the risk, what data is behind it.

## Verify report: `<date>-security-verify.md`

```markdown
# Verification of "<title of the text>", <date>

Source: <who wrote it, when>. Checked against the live system on <date time>, from <where>.

| # | Claim | Verdict | What is true | Proof |
|---|---|---|---|---|
| 1 | "nothing else found" | Wrong | 7 items are still open (list below) | Ledger rows D-02, P-04, ... re-checked today |
| 2 | "Test server: fully separate from production" | Rounded up | Server and data are separate. Login, SMS and push keys are the same as production | Hash comparison of the two env files, 4 shared |
| 3 | "old photo copies made Admin-only on 3/12" | Confirmed | 8,400 files; 120 of 120 sampled old links refused | Probe from outside, 3/16 10:40 UTC |
| 4 | "Cloud users: no MFA yet" | Out of date | Both users have MFA since 3/14 | list-mfa-devices |

## Left out of the text
Open items in the ledger that the text does not mention.

## Done since, not in the text
Fixes made after the text was written.

## New findings
Things found during this verification, each with its new ledger ID.

## Not re-checked today
Claims that are checkable but not with today's access, with the last check's date and what would settle them.

## Someone else's to confirm
Claims that depend on a console or a decision we can't see, with who can confirm.
```

Start the report with one paragraph, "How it was checked": the access used today (outside requests, cloud API, server, database, consoles) and what was not available. End it with a line of counts by verdict.

## Message to the PM or client

Short, in the reader's language, copyable. No file paths, bucket names, commands or steps someone could use to exploit an open item. Order:

```markdown
Hi <name>, thanks for the report. Most of it is correct, but please change these points before it goes to <reader>.

Corrections
1. <What to change, and the right wording.>
2. ...

Done
* <date>: <what, in terms of what is now protected>. <What was not tested, if anything.>

Still open, please add an owner and a target date
* <What an outsider could do, in one sentence>. <What we know about misuse>. <What we will do and when, or what we wait for>.
```

Rules for this message:

- Each correction says what to write instead, so the reader can paste it.
- Say once, at the top, what was re-checked today and what is quoted from the last check; mark single lines "re-checked today" where it matters.
- "Done" items carry the date, and say "tested" only when tested on the live system. A fix that could not be tested on real data says so: "live and tested in code, but production has no such orders yet".
- Give real numbers and how sure they are: "8,400 files, at least 900 with a GPS location". For a number that will change, say "about" and why.
- Say plainly what can't be ruled out: "I found no sign that anyone collected them, but we can't fully rule it out."
- Anything with downtime states how long it took or will take.
- Ask for the one thing you need from them (an owner, a date, a confirmation), once.

## Reply in the chat

In the user's language, at most about ten lines:

1. Anything urgent first, in one line.
2. Counts, using the report's own verdict or status names (for a Verify: confirmed, wrong, out of date, rounded up, not re-checked, someone else's).
3. The two or three findings that matter, each as what an outsider could reach.
4. Decisions the user must make, each with a recommendation.
5. The message for the PM in a copyable block, if asked.
6. File paths.
