# Personal data law: what a security check should raise

This is not legal advice and you are not the lawyer. Its purpose is narrower: a security check sees facts that create legal duties (who can read the data, where copies are, how long logs are kept, who outside the company touches it, when a leak was noticed). Raise those as **questions for the data owner and their legal adviser**, with the fact attached. Don't write "this violates the law" in a report; write "the law appears to require X; we have Y; please confirm."

Laws change. The figures below were gathered in late 2026 from secondary sources (law-firm summaries and news), and some sources disagreed. Before quoting a deadline or a threshold to anyone, read the current text or ask the adviser.

## Questions that apply almost everywhere

| Fact the check finds | Question to raise |
|---|---|
| The list of personal data and where it lives (checklist area 1) | Does the privacy policy list every kind of data collected, including the ones people forget (birth date, location inside photos, last login IP, social login IDs)? |
| Third parties receiving data (hosting, chat, SMS, email, push, analytics, payment, couriers, partners or sellers on a marketplace) | Is each one named in the privacy policy as a processor or a recipient, with a contract? Did customers agree where agreement is needed? |
| People outside the country reading the data (an overseas development team, support staff, cloud region abroad) | Is this a cross-border transfer under the law, and is its legal basis in place and disclosed? |
| One role seeing another person's contact details (seller sees buyer) | Is it limited to what the task needs, for as long as it needs, and disclosed? |
| Access logs: who looked at personal data, kept how long | Does the law set a minimum retention and a review schedule for access records? |
| Shared admin accounts | Can the organisation show which person accessed which record? Most laws assume it can |
| Fields stored in plain text | Which fields does the law require to be encrypted at rest and in transit (passwords, national IDs, card and bank account numbers, biometric data)? |
| Old exports, dumps, data of closed accounts, data from the previous system | Is there a retention period and a deletion step, and is it being followed? |
| Test systems with real data | Is that allowed without masking? |
| An exposure that was open for a time | Is it a notifiable breach? Who decides, by when, and who is told? |
| No written plan for a breach | Who is the contact, what is the deadline, where is the template? |
| Marketing messages | Is consent for marketing separate, recorded with a date, and respected by every sender (SMS, email, push, messenger)? Night-time sending rules? |
| Children | Does the service collect data from children, and is guardian consent handled? |

## If you find a real exposure

The clock in most laws starts when the organisation **becomes aware**. So:

1. Write down the time you found it and tell the user at once.
2. Keep the evidence (don't clean logs, don't delete the exposed copy before the owner decides).
3. Give the facts a notification needs: what data, how many people (with how it was counted), since when, how reachable, any sign of access, what has been done.
4. Leave "is this reportable" to the data owner and adviser, the same day. A developer saying "it's probably fine" is how deadlines get missed.

## South Korea (PIPA, 개인정보 보호법)

Regulator: Personal Information Protection Commission (PIPC, 개인정보보호위원회); reports can also go through KISA. The technical rules are in the notice 개인정보의 안전성 확보조치 기준 (standard for measures to ensure the safety of personal information), unified for all controllers in 2023 and amended in 2025 (in force 31 October 2025).

Points a check should raise, each to be confirmed against the current text:

- **Breach notification.** Notify affected people without delay, even for one person. Report to the PIPC or KISA within 72 hours of becoming aware when 1,000 or more people are affected, or when sensitive data or unique identifiers are involved, or when the leak came from outside illegal access. Processors acting for a controller carry the same duties. Amendments reported for 2026 widen "breach" to include forgery, alteration and damage, and add a duty to tell people when a leak is only possible; fines were raised.
- **Encryption (Article 7 of the notice).** Passwords stored with a one-way hash; authentication data encrypted in transit and at rest; unique identifiers (resident registration, passport, driver's licence, alien registration numbers), card numbers, **bank account numbers** and biometric data encrypted when stored.
- **Access control (Articles 5 and 6).** Individual accounts, no sharing; rights granted by need and the grant records kept; lock or limit after repeated failed sign-ins; a secure authentication method (for example a second factor or VPN) for access from outside; the 2025 amendment widened these from "handlers" to everyone who connects to the system, such as sellers on a marketplace.
- **Access records (Article 8).** Keep records of who accessed the personal data system (account, time, address, what was done) for at least one year, longer for large or sensitive processing, and review them regularly. Check the current retention periods and the review interval in the text. The 2025 amendment extends this to everyone who connects, not only staff.
- **Entrusting processing (Article 26).** A written contract with each processor (purpose, scope, limits on re-entrusting, safety measures), the processors disclosed in the privacy policy, and supervision.
- **Transfers abroad (Article 28-8).** Providing, entrusting or storing personal data outside Korea, **including people abroad viewing it**, needs a legal basis: separate consent, or entrusting needed to perform the contract with the customer and disclosed in the privacy policy, or a recognised certification or adequacy decision. An overseas development or support team with production access is the case to raise.
- **Providing data to third parties (Article 17).** Giving a buyer's details to a seller is provision to a third party unless structured as entrusting: it needs a basis and disclosure.
- **Retention and destruction (Article 21).** Destroy data without delay when the purpose ends or the period expires; keep what other laws require (commerce records) separately.
- **Marketing.** Separate consent for advertising messages, rules for night-time sending, and periodic re-confirmation, under the network act.
- **Under 14.** Guardian consent.
- **ISMS-P certification** is mandatory only above size thresholds, but its control list is a good checklist.

## Vietnam (Law on Personal Data Protection, No. 91/2025/QH15)

In force 1 January 2026, with Decree 356/2025/ND-CP replacing Decree 13/2023. Enforcement sits with the Ministry of Public Security.

- **Breach notification** within 72 hours, by the prescribed form, in writing or through the national portal. Sources disagree on whether the clock runs from detection or occurrence: confirm.
- **Consent** is the main legal basis; it must be explicit and provable. Sensitive data has stricter handling.
- **Impact assessments**: a processing impact assessment dossier, and a cross-border transfer impact assessment when data of Vietnamese people leaves the country, filed with the ministry and kept up to date.
- A data protection officer or unit where required; contracts with processors.

## Elsewhere

- **EU / UK (GDPR):** report to the authority within 72 hours of awareness unless the breach is unlikely to create a risk; tell affected people when the risk is high; processors tell the controller without undue delay; records of processing; transfer rules.
- **Other countries:** find the equivalent of five things: the regulator, the breach deadline, what must be encrypted, access-record rules, and transfer rules.
