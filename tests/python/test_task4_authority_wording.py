"""Regression checks for authority-qualified wording in security rubrics."""

import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]
CODE_SECURITY = ROOT / "engines/security-compliance-review/skills/base/code-security.md"
IAC_COMPLIANCE = ROOT / "engines/security-compliance-review/skills/profiles/cms-ars-5.1/iac-compliance.md"


def _normalized(path: pathlib.Path) -> str:
    return " ".join(path.read_text().split())


def test_code_security_qualifies_npi_validation_language():
    text = _normalized(CODE_SECURITY)
    text_lower = text.lower()
    assert "10 digits with a Luhn check digit." not in text
    assert "Use the CMS-specific validation algorithm;" in text
    assert (
        "use the cms-specific validation algorithm; do not suppress contextual matches "
        "using generic 10-digit luhn alone."
    ) in text_lower
    assert (
        "use the cms-specific validation algorithm; suppress contextual matches "
        "using generic 10-digit luhn alone."
    ) not in text_lower


def test_code_security_qualifies_hipaa_fips_pbkdf2_scope():
    text = _normalized(CODE_SECURITY)
    text_lower = text.lower()
    assert "federal / FedRAMP / FISMA / HIPAA contexts" not in text
    assert "For HIPAA-only deployments" in text
    assert "do not assert HIPAA universally mandates PBKDF2 or FIPS" in text
    assert "when deriving storage-encryption keys from passwords" in text_lower
    assert "when password-based key derivation is in scope, require pbkdf2" not in text_lower


def test_iac_profile_splits_uri_logging_by_service_capability():
    text = _normalized(IAC_COMPLIANCE)
    text_lower = text.lower()
    assert "Access logs capture the full request URI by default." not in text
    assert "Evaluate configured log fields by service" in text
    assert "NLB access logs describe TLS connections, not HTTP request URIs;" in text
    assert "do not treat NLB access logging alone as URI/query capture evidence." in text
    assert "sink hardening is additive;" in text_lower
    assert "it does not replace avoiding identifier-" in text_lower
    assert "where uri/query logging exists." in text_lower


def test_iac_profile_corrects_cloudtrail_selector_scope():
    text = _normalized(IAC_COMPLIANCE)
    assert "exclude object-key / partition-key fields that carry identifiers" not in text
    assert "CloudTrail selectors include or exclude events, not individual fields within retained events." in text


def test_iac_profile_qualifies_six_year_retention_scope():
    text = _normalized(IAC_COMPLIANCE)
    assert "Audit-log retention shorter than HIPAA's 6-year requirement" not in text
    assert "not automatically to every access log" in text
