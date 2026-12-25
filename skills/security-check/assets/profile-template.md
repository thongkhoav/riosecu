# <Project> security profile

Stable facts for security checks. Sensitive: keep out of Git. Update it whenever a check teaches something new. No secret values here, only names and locations.

Last updated: <date>

## People

| Role | Who | Notes |
|---|---|---|
| Asks for and receives security reports | <PM, CTO, client contact> | <language they read, how they want dates> |
| Holds the cloud account owner (root) | | |
| Can approve production changes | | |
| Left the project | <name, date> | <where their access was removed, where it is still open> |

## Environments

| Environment | Addresses | Server | How to reach it | Data |
|---|---|---|---|---|
| Production | | | `ssh <alias>` | real / test |
| Test | | | | demo / masked copy |
| Old system, still running | | | | |

## Where personal data lives

- Database tables: <table (what personal fields)>
- File storage: <bucket/folder: what, public or private, how it is served>
- Logs: <which, kept how long>
- Backups: <where, kept how long, who can read>
- Exports and copies off the servers: <drive, laptop, shared folder: what exactly is in them, encrypted or not>
- Previous provider: <what is still there, who can delete it>

## What must be private, and how that is enforced

| Thing | Enforced by | Not covered |
|---|---|---|
| <contracts> | <CDN rule on these folders> | <folders the rule does not cover> |

## Proof commands

The exact read-only command that proves each important fact, so the next check takes minutes.

| Fact | Command or steps | Expected |
|---|---|---|
| Root has MFA and no keys | `aws iam get-account-summary ...` | MFA 1, keys 0, certs 0 |
| Private folder refuses direct links | `probe-links.sh https://<host> /<folder>/<real file>` | 10 of 10 refused |
| Database port closed to the internet | `nc -z -w 5 <ip> 5432` from an outside network | non-zero exit |

## Rules for this project

- <Production database: what is allowed, what is not>
- <Who must say yes before a production change>
- <What may never be turned on or run>

## Traps

Things that silently undo a fix or make a check lie. Each with the date it was learned.

- <A data wipe or seed restores an old admin password: re-check admin passwords after every wipe.>
- <A file sync from the export folder re-publishes private files: move them out first.>
- <A cached report shows yesterday's state.>

## Third-party consoles

| Tool | Used for | Owner of the console | Our members | Last seen |
|---|---|---|---|---|
| | | | | never |
