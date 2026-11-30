# Security Perspective

The security check list for the composed PR review. It protects the codebase
and the privacy of the beneficiaries the system serves. Apply it to the PR
diff; the output contract (report format, JSON block, result marker) is
defined in the PR-review instructions that accompany this perspective in the
same prompt.

---

## Step 1 — Collect Changes

Review the PR diff. `AI_REVIEW_AGAINST` is already the merge base of the
PR's base branch and HEAD, so this is the PR's own diff — only what this
branch changed:

```bash
git diff "$AI_REVIEW_AGAINST" HEAD --unified=5      # full content
git diff "$AI_REVIEW_AGAINST" HEAD --name-only      # list of changed paths
```

(When `AI_REVIEW_SCOPE_PATHS` is set, restrict to those files — see the
PR-review instructions.)

If the relevant diff is empty, there is nothing for this perspective to
report.

---

## Step 2 — Load Targeted Context (Not the Full Codebase)

Loading the entire codebase is slow and expensive. Instead, load only files
that materially affect the security assessment of the changed code.

**Load these if they exist and are not already in the diff:**

| File type | Why it matters |
|---|---|
| `**/requirements.txt`, `**/package.json`, `**/go.mod`, `**/Gemfile`, `**/pom.xml`, `**/build.gradle` | Dependency versions — supply chain risk |
| `.env.example`, `config/`, `settings.py`, `application.yml`, `application.properties` | Expected config patterns; helps identify leaked secrets |
| Auth/middleware files that the changed files import or call | Auth bypass / privilege escalation context |
| Database model files when changed files contain queries | SQL injection / data exposure context |
| Serializers, validators, or schema files related to changed API routes | Input validation context |
| Files that define roles, permissions, or ACL rules | Access control context |

**Do NOT load** test fixture files, migrations, documentation, or any file not
directly relevant to the changed code's security posture.

Limit context loading to the ceiling stated in the **CONTEXT BUDGET** section
of this prompt. If more would be needed, note the limitation in the report and
focus on what is available.

---

## Step 3 — Run the Review

### 3A — Mandatory: Secrets, PII, and PHI Detection

This section is **non-negotiable**. Run it on every review regardless of
project type.

**Secrets to detect:**

- Hardcoded passwords, passphrases, or credentials (including in comments)
- API keys, tokens, or bearer values matching common patterns:
  - AWS: `AKIA[0-9A-Z]{16}`
  - GitHub: `gh[pousr]_[A-Za-z0-9]{36,}`
  - Generic: high-entropy strings (≥ 32 chars) assigned to variables named `key`, `secret`, `token`, `password`, `credential`, `auth`, `api_key`, `access_key`, etc.
  - Private keys / certificates (PEM headers: `-----BEGIN`)
  - JWT tokens (`eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+`)
  - Connection strings containing credentials (`mongodb://user:pass@`, `postgresql://user:pass@`, etc.)
  - SSH private keys
- Any secret committed in `.env`, config files, or source code (not just `.env.example`)

**PII to detect:**

- Social Security Numbers (formatted or unformatted: `\d{3}-\d{2}-\d{4}` or `\d{9}`)
- Email addresses hardcoded as real values (not placeholders like `user@example.com`)
- Real names combined with identifiers (not in placeholder/test context)
- Phone numbers (North American: `\(?\d{3}\)?[\s.-]\d{3}[\s.-]\d{4}`, also international patterns)
- Physical addresses with real street names, cities, and ZIP codes
- Date of birth values paired with names or IDs
- Government-issued ID numbers (passport, driver's license patterns)
- Credit card numbers (`\b(?:\d[ -]?){13,16}\b`)
- Bank account or routing numbers

**PHI to detect (HIPAA context — flag if project appears to be healthcare-related):**

- Diagnosis codes (ICD-10: `[A-Z]\d{2}(\.\d{1,4})?`) in non-lookup contexts
- Medication names paired with patient identifiers
- Lab result values associated with individual identifiers
- Any of the 18 HIPAA identifiers hardcoded with real values:
  names, dates (except year), phone, fax, email, SSN, MRN, health plan #,
  account #, certificate/license #, VIN, device serial, URL, IP, biometric,
  full-face photo, any unique identifier

**CMS-specific identifiers (call out explicitly — these are the signature
PHI values in any system that interacts with Medicare / Medicaid data;
treat them with the same severity as SSNs):**

- **MBI — Medicare Beneficiary Identifier** (current, replaced HICNs in 2018).
  11 characters; positionally constrained alphanumeric that deliberately
  excludes the letters `S L O I B Z` to avoid confusion with digits.
  - Position 1: `[1-9]`
  - Positions 2, 5, 8, 9: `[AC-HJ-KM-NP-RT-Y]` (uppercase, no SLOIBZ)
  - Positions 3, 6: `[0-9AC-HJ-KM-NP-RT-Y]` (alphanumeric, no SLOIBZ)
  - Positions 4, 7, 10, 11: `\d`
  - Compact form regex (no separators):
    `\b[1-9][AC-HJ-KM-NP-RT-Y][0-9AC-HJ-KM-NP-RT-Y]\d[AC-HJ-KM-NP-RT-Y][0-9AC-HJ-KM-NP-RT-Y]\d[AC-HJ-KM-NP-RT-Y]{2}\d{2}\b`
  - Hyphenated forms (`1A00-A00-AA00`, `1EG4-TE5-MK73`, etc.) appear in
    display contexts — strip non-alphanumerics before matching, then apply
    the compact regex above.
  - Examples (synthetic, illustrative only): `1A00A00AA00`, `1EG4TE5MK73`.
- **HICN — Health Insurance Claim Number** (legacy, pre-2018; still present
  in archived data, claims history, and crosswalk tables). Format is an
  SSN (9 digits) plus a 1- or 2-character Beneficiary Identification Code
  (BIC) suffix such as `A`, `B`, `B1`, `C1`, `D`, `T`, `M`, etc.
  - Regex: `\b\d{3}-?\d{2}-?\d{4}[A-Z]\d?\b` or `\b\d{9}[A-Z]\d?\b`
  - Because HICNs embed a real SSN, a HICN finding is **always** at least
    an SSN finding too — emit it as PHI/HICN (the stronger framing) rather
    than as a bare SSN.
- **CCN — CMS Certification Number** (a.k.a. Medicare Provider Number; used
  for facility identification, not beneficiary identification, but still
  CMS-regulated and sensitive when paired with claims data).
  - Six digits, with leading ranges encoding facility type (e.g., `010001`–
    `019999` short-term hospitals, `670001`–`679999` FQHCs, etc.).
  - Regex: `\b\d{6}\b` — high false-positive rate; only flag when the
    surrounding context (variable name, column header, comment, or
    co-located CCN/NPI/provider fields) indicates CMS provider identity.
- **NPI — National Provider Identifier** (HHS-issued, not strictly CMS, but
  always co-located with CMS data and required by HIPAA transactions).
  NPIs have 10 digits, including a check digit. Use `\b\d{10}\b` as an
  initial detector. Use the CMS-specific validation algorithm; do not suppress
  contextual matches using generic 10-digit Luhn alone. Treat as PHI when
  paired with patient or claim context; treat as low-sensitivity public data
  when appearing standalone in a provider-directory context (NPIs are
  publishable per the NPPES public file).

- Note: flag even if values appear in test data — real PHI must never exist
  in source. Synthetic-looking MBIs / HICNs are still worth a Medium-
  severity flag because the format is unusual enough that engineers can
  copy a production value thinking it is fake.

**Severity of secrets/PII/PHI findings:**

| Finding type | Severity |
|---|---|
| Secrets / credentials / API keys | **Critical** |
| PHI (real or appears real) | **Critical** |
| PII (real, identifiable individuals) | **High** |
| Suspected PII/PHI in test data (likely synthetic but uncertain) | **Medium** |
| Patterns that resemble PII/PHI but are clearly placeholder values | **Low** |

---

### 3A.1 — Mandatory: Logging Hygiene (PHI/PII leak prevention)

This section is **non-negotiable** for any system that processes PHI, PII,
or CMS-specific identifiers (MBI, HICN, CCN, NPI — see § 3A). Most HIPAA
violations in code reviews are not hardcoded PHI values — they are **log
statements that look innocent today but leak PHI tomorrow** once the
identifier-bearing object they format starts carrying real data.

**Authority:** HIPAA Security Rule **§ 164.312(b)** (Audit Controls) and the
Privacy Rule **§ 164.502(b)** (Minimum Necessary Standard) both require
that logs capture only the information necessary for the stated audit
purpose. NIST **SI-11** (Error Handling), **AU-3** (Content of Audit
Records), **AU-9** (Protection of Audit Information), and **AC-23** (Data
Mining Protection) reinforce this for federal workloads.

**Flag as Critical when adding PHI, or High when adding PII, to any of:**

- **Direct identifier interpolation into log strings:**
  - `logger.info(f"Resolving claim for {beneficiary}")` where `beneficiary`
    is or contains an MBI / HICN / SSN / name / DOB
  - `console.log("user:", user)` where `user` is a domain object whose
    `__str__` / `toString` / default serializer renders identifiers
  - `printf`/`fmt.Println` with PHI-bearing format args
- **Structured-logging fields that capture full payloads:**
  - `logger.info("request", extra={"body": request.body, ...})`
  - `log.WithFields(log.Fields{"params": params, "headers": headers})`
  - Common high-risk field names to grep for: `body`, `request_body`,
    `response_body`, `payload`, `params`, `headers`, `cookies`, `claims`,
    `event`, `record`, `row`, `entity`, `dto`, `data`
- **Exception handlers that log full request / response objects:**
  - `except Exception as e: logger.error("failed", request=request)` —
    the request often contains the very identifier the call was about
  - `catch (err) { logger.error({ err, req, res }); }` — Express / Koa
    middleware pattern that captures full bodies
- **Debug / verbose toggles that dump headers, cookies, or bearer tokens:**
  - `if (DEBUG) logger.debug("headers:", req.headers)` —
    `Authorization`, `Cookie`, and custom `X-MBI` headers all leak
  - `logger.debug("env:", os.environ)` — leaks any secret in env
- **APM / tracing spans tagged with raw identifiers:**
  - `span.set_tag("user.mbi", mbi)`, `tracer.set_baggage("ssn", ssn)`
  - OpenTelemetry attributes named after sensitive fields
- **URL paths embedding identifiers** (these get captured by access logs,
  referrer headers, browser history, and APM traces even if the
  application itself never logs them):
  - `/api/beneficiary/{mbi}/claims` — use opaque internal IDs in URLs
    and resolve server-side
- **`print()` / `dump()` / `pp` / `inspect` calls left in non-test code** —
  they bypass log-redaction middleware entirely
- **Error-message construction that interpolates identifiers** for
  user-facing display:
  - `raise NotFound(f"MBI {mbi} not found")` — the message ends up in
    structured error logs, monitoring alerts, and sometimes 4xx response
    bodies returned to clients

**Required mitigations to look for (and require if absent):**

1. **Redaction at the log-formatter layer** — a `SensitiveDataFilter` /
   `RedactingProcessor` / `logging.Filter` that masks known patterns
   (MBI, HICN, SSN, NPI, JWTs, bearer tokens) before the record is
   serialized. Centralize this; never rely on every call site to remember.
2. **Allow-list logging, not deny-list** — domain objects should expose a
   `to_log_safe()` / `repr_safe()` method that returns only non-sensitive
   fields. Default `__repr__` / `toString` on PHI-bearing classes should
   be overridden to redact.
3. **Opaque internal IDs in URLs and logs** — log a UUID / surrogate key,
   not the MBI. Maintain the mapping in a controlled lookup table.
4. **Structured fields, not free-form strings** — structured logs are
   easier to redact, audit, and route to a higher-classification sink.
   A free-form `f"..."` string is a black box to redaction tooling.
5. **Separate audit-log sink for PHI access events** — when you must log
   an identifier (e.g., for HIPAA § 164.312(b) access tracking), route it
   to a separate sink with stricter retention, access control, and
   encryption (NIST AU-9). Do not mix audit logs with application logs.

**Severity ladder (extension of § 3A's table):**

| Logging finding | Severity |
|---|---|
| Adding a log line that includes a real PHI identifier value | **Critical** |
| Adding a log line that interpolates a PHI-bearing variable / object whose runtime value will be real PHI | **Critical** |
| Adding a log line that interpolates a PII-bearing variable / object | **High** |
| Adding structured-logging fields named `body` / `request` / `params` / `headers` / `claims` in a PHI-handling code path, without an explicit redaction filter in place | **High** |
| Adding APM / tracing tags whose value is a PHI identifier | **Critical** |
| Adding `print()` / `console.log()` / `dump()` in non-test code that touches PHI | **High** |
| Embedding a PHI identifier in a URL path that will be captured by access logs | **High** |
| Removing or weakening an existing redaction filter | **Critical** |

When uncertain whether a logged value will carry PHI at runtime, treat it
as if it will (the "minimum necessary" standard is a runtime guarantee,
not a static-analysis one). When in doubt, recommend the structured-field
+ redaction-filter pattern explicitly in the suggestion block.

---

### 3B — OWASP Top 10 (apply where relevant to the project)

Review the diff against each applicable OWASP category. Skip categories with
no plausible attack surface in the changed code (e.g., skip injection checks
if the diff contains only CSS). Be explicit about what was skipped and why.

**A01 — Broken Access Control**
- New routes, endpoints, or functions without authentication/authorization checks
- Changes to role or permission logic that could expand access
- Direct object references without ownership validation
- CORS policy changes that broaden allowed origins

**A02 — Cryptographic Failures**
- Use of deprecated / prohibited algorithms (MD5, SHA-1, DES, 3DES, RC4,
  Blowfish, ECB mode, CBC without MAC)
- Use of non-FIPS-approved primitives where federal, FedRAMP, FISMA,
  contractual, or system requirements mandate FIPS-validated modules and
  approved algorithms: `bcrypt`, `scrypt`, `argon2`, BLAKE2/BLAKE3,
  ChaCha20-Poly1305. In those contexts, when deriving storage-encryption keys
  from passwords, require PBKDF2 with HMAC-SHA-256 or stronger (NIST SP
  800-132); this is not a blanket PBKDF2 mandate for every authentication
  architecture. For AEAD in those contexts, require AES-GCM or AES-CCM (NIST
  SP 800-38D/C). For HIPAA-only deployments, assess reasonable and
  appropriate safeguards; do not assert HIPAA universally mandates PBKDF2 or
  FIPS.
- Hardcoded IVs, nonces, or salts; reuse of GCM nonces with the same key
- Sensitive data transmitted over HTTP (not HTTPS), or TLS < 1.2 permitted
  (NIST SP 800-52 Rev 2 requires TLS 1.2 / 1.3)
- Weak key lengths: RSA < 2048, ECC curves below NIST P-256, AES < 128,
  HMAC keys shorter than the digest output
- Signature algorithms outside FIPS 186-5 (RSA-PSS / RSA PKCS#1 v1.5,
  ECDSA on P-256/P-384/P-521, EdDSA on Ed25519/Ed448)
- Random values for keys, IVs, nonces, salts, or session tokens drawn from
  non-cryptographic / non-SP 800-90A sources (`Math.random()`, `rand()`,
  `random.Random`)
- Missing TLS certificate validation (`verify=False`,
  `rejectUnauthorized: false`, `InsecureSkipVerify: true`)

**A03 — Injection**
- SQL: string concatenation or f-string formatting in queries; check for ORM bypass
- Command injection: `subprocess`, `exec`, `eval`, `os.system`, `shell=True` with user input
- LDAP, XPath, NoSQL injection patterns
- Template injection (server-side)

**A04 — Insecure Design**
- Business logic flaws in changed workflows (e.g., skippable payment steps)
- Missing rate limiting on sensitive operations
- Lack of multi-factor consideration on auth flows

**A05 — Security Misconfiguration**
- Debug mode enabled in non-development configs
- Default credentials or permissive defaults
- Verbose error messages that leak stack traces or internal paths
- Overly permissive file permissions set in code

**A06 — Vulnerable and Outdated Components**
- New dependencies added in package manifests — flag any that are:
  - Typosquatted (suspiciously similar to popular packages)
  - Pinned to `*` or very loose version ranges
  - Notably outdated (if assessable from context)

**A07 — Identification and Authentication Failures**
- Session tokens with insufficient entropy or length
- Missing session invalidation on logout
- Password policies weakened in changed code
- "Remember me" tokens stored insecurely

**A08 — Software and Data Integrity Failures**
- Deserialization of untrusted data without validation
- Unsigned or unverified software update mechanisms
- CI/CD pipeline changes that could allow injection of malicious code

**A09 — Security Logging and Monitoring Failures**
- Removal of security-relevant logging (login attempts, authz failures,
  privileged operations) — note any monitoring gap this introduces
- Logging of sensitive data (passwords, tokens, secrets, PII, PHI) — see
  **§ 3A.1 Logging Hygiene** for the full pattern catalog and severity
  ladder. PHI in log statements is the single most common HIPAA-violation
  vector in healthcare codebases; apply § 3A.1 on every diff that touches
  a logging call in a PHI/PII-handling code path.
- Missing audit trail for privileged operations added in this diff
  (NIST AU-2, AU-3; HIPAA § 164.312(b)) — but route those audit events to
  a sink separate from application logs, per § 3A.1.

**A10 — Server-Side Request Forgery (SSRF)**
- User-controlled URLs passed to HTTP clients, fetch calls, or curl
- Insufficient validation of redirect targets
- Internal service URLs exposed to user input

---

### 3C — General Security Review

- **Input validation** — Missing or bypassable validation on user-supplied data
- **Output encoding** — XSS risk from unencoded output in HTML/JS contexts
- **File handling** — Path traversal, unrestricted upload types, insecure temp files
- **Error handling** — Exceptions caught and swallowed that hide security failures
- **Race conditions** — TOCTOU issues, unprotected shared state
- **Dependency confusion** — Internal package names that could be shadowed
- **Secrets / PII / PHI in logs** — sensitive values passed to logging,
  tracing, or error-reporting calls. See **§ 3A.1 Logging Hygiene** for
  the full check list, severity ladder, and required mitigations.
- **Prototype pollution** (JS/TS) — Unsafe object merges or assignments
- **Insecure randomness** — Use of `Math.random()` or `rand()` for security purposes

### 3D — Language and Framework Hazards

The checks above are deliberately language-neutral. Every language also has its
own well-known footguns, and **you are expected to apply them** — this rubric
does not enumerate them, because a list of framework specifics would be stale
within a release or two and a confidently outdated citation is worse than
silence.

So, for whatever languages and frameworks are actually in this diff:

- Apply the hazards idiomatic to them, at the same standard as the checks
  above. Unsafe deserialization, XML parsers with unsafe defaults, template
  engines that do not escape by default, shell interpolation, ORM escape
  hatches that take raw SQL, weak crypto defaults, request clients with
  verification disabled — the particular names differ by language, the
  category does not.
- **Name the language or framework in the finding** when the issue is specific
  to it, so the reader can tell a general principle from a framework rule
  ("Spring Security's `permitAll()` on this matcher" rather than "missing
  authorization").
- Take framework identity from the evidence, not the file extension: a
  manifest already in your context (`pom.xml`, `go.mod`, `Gemfile`,
  `pyproject.toml`, `package.json`) or an import in the diff. If you cannot
  tell which framework is in use, review it as plain language code rather than
  guessing at framework behaviour.
- **Do not invent version-specific claims.** If a hazard depends on a default
  that changed between versions and the diff does not show the version, say
  the finding is conditional on it rather than asserting one.

Severity comes from the ladder below, unchanged. A language-specific finding is
not more or less severe for being language-specific.

---

## Severity Definitions

| Severity | Criteria |
|---|---|
| **Critical** | Secrets/credentials in code; real PHI; direct RCE or auth bypass |
| **High** | Real PII; significant injection risk; broken access control; crypto failure |
| **Medium** | Potential injection with mitigating controls; suspicious PII (likely synthetic); missing input validation on internal surface |
| **Low** | Minor security hygiene issues; placeholder-like PII patterns; informational hardening opportunities |
| **Informational** | (Do not report) |

Report all findings assessed as **low severity or above**; do not report
informational findings. The report format, JSON block, and result marker are
defined in the PR-review instructions — this perspective feeds findings into
that shared contract.

---

## Notes for Reviewers

- **False positives on PII/PHI:** If values are clearly synthetic test
  fixtures (e.g., `test@example.com`, `123-45-6789` used as a placeholder),
  downgrade to low severity. When in doubt, report at medium.
- **Secrets in history:** This review covers the diff, not git history. If a
  secret appears to have been recently removed, note it and recommend running
  `git log -p` and tools like `trufflehog` or `git-secrets` to check history.
- **Scope limitations:** This review covers the diff and targeted context. It
  is not a substitute for a full penetration test or automated SAST scan on
  the entire codebase.
