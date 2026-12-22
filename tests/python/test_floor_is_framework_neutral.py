"""Checks rubric-floor invariants shared by engine and Copilot instructions.

The framework-neutral floor must not name framework revisions directly; those
belong in profile overlays. This file also cross-checks key severity examples
that are expected to follow the shared security severity ladder.
"""

import pathlib
import re

import pytest

ROOT = pathlib.Path(__file__).resolve().parents[2]
FLOORS = sorted(ROOT.glob("engines/*/skills/base/*.md")) + sorted(
    ROOT.glob("copilot-instructions/base/instructions/*.md")
)

# Revision markers: a framework name followed by an edition.
REVISIONS = {
    "cms-ars-revision": re.compile(r"\bCMS\s+ARS\s+\d+\.\d+", re.I),
    "nist-800-53-revision": re.compile(r"800-53\s+Rev(ision)?\.?\s*\d+", re.I),
    "pci-dss-revision": re.compile(r"\bPCI[\s-]?DSS\s+v?\d+\.\d+", re.I),
}

def _bundled_profile_names():
    """Profile directory names, from the filesystem — never a hardcoded list."""
    return {
        d.name
        for d in list(ROOT.glob("engines/*/skills/profiles/*"))
        + list(ROOT.glob("copilot-instructions/profiles/*"))
        if d.is_dir()
    }


def _points_at_a_profile(text):
    """Does this paragraph name a profile in backticks?

    A pointer to where a framework lives is legitimate in the floor:
    "`cms-ars-5.1` adds CMS ARS 5.1 / NIST SP 800-53 Rev 5 citations".

    Matching the bare English word "profile" was NOT enough, and is how the
    first version of this test passed while the real leak was injected back in:
    the instruction lives in a long paragraph that uses the word "profile"
    several times, so the whole block was excused. It has to be a backticked
    profile NAME, and the names come from disk so this cannot drift.
    """
    return any(f"`{name}`" in text for name in _bundled_profile_names())


def test_there_are_floor_files_to_check():
    # A glob that matched nothing would make this vacuous.
    assert FLOORS, "no floor rubric files found"
    assert len(FLOORS) >= 4, [str(p.relative_to(ROOT)) for p in FLOORS]


def test_both_floors_are_in_scope():
    """Named separately so adding a tree cannot silently drop one.

    `len(FLOORS) >= 4` was satisfied by the engine alone, so a glob that
    stopped matching the Copilot tree would leave the count healthy and the
    coverage gone — the exact shape of the gap this test was widened to close.
    """
    trees = {p.parts[-4] for p in FLOORS}
    assert "copilot-instructions" in trees, sorted(trees)
    assert any(t != "copilot-instructions" for t in trees), sorted(trees)


def _paragraphs(text):
    """(first line number, joined text) per blank-line-separated block.

    Scanned by paragraph, not by line: this prose is hard-wrapped, so a
    sentence like "Use the `cms-ars-5.1` profile for CMS ARS 5.1 / NIST 800-53
    Rev 5 mapping" spans two lines, and a line-based check sees the second half
    as a bare revision with no profile pointer.
    """
    para, start = [], 1
    for n, line in enumerate(text.splitlines(), 1):
        if line.strip():
            if not para:
                start = n
            para.append(line)
        elif para:
            yield start, " ".join(para)
            para = []
    if para:
        yield start, " ".join(para)


@pytest.mark.parametrize("path", FLOORS, ids=lambda p: f"{p.parts[-4]}/{p.name}")
def test_floor_names_no_framework_revision(path):
    offenders = []
    for n, para in _paragraphs(path.read_text()):
        if _points_at_a_profile(para):
            continue
        for name, rx in REVISIONS.items():
            if rx.search(para):
                offenders.append(f"{path.relative_to(ROOT)}:{n} ({name})  {para.strip()[:90]}")
    assert not offenders, (
        "the framework-neutral floor names a framework revision:\n  "
        + "\n  ".join(offenders)
        + "\n\nMove it into the profile that owns that framework. The floor is "
        "loaded by every run, including programs with no relationship to it — "
        "and with versioned profiles as siblings, a revision here contradicts "
        "whichever profile is actually loaded."
    )


@pytest.mark.parametrize(
    "tree,pattern",
    [
        ("engine", "engines/*/skills/profiles/*/*.md"),
        ("copilot", "copilot-instructions/profiles/*/instructions/*.md"),
    ],
)
def test_the_citation_capability_moved_rather_than_vanished(tree, pattern):
    """The complement, asserted per tree.

    Without this, the rule above could be 'satisfied' by stripping revisions
    everywhere, which would quietly gut what a compliance profile is for.

    Per tree rather than across both, because a single global assertion is
    satisfied by the engine profiles alone — so stripping every revision out
    of the Copilot profiles would leave it green while removing the whole
    reason that tree has profiles.
    """
    profiles = sorted(ROOT.glob(pattern))
    assert profiles, f"no {tree} profile rubric files matched {pattern}"
    bearing = [
        p.relative_to(ROOT)
        for p in profiles
        if any(rx.search(p.read_text()) for rx in REVISIONS.values())
    ]
    assert bearing, (
        f"no {tree} profile names a framework revision — the citation "
        "capability was removed from the floor without landing anywhere"
    )


# Keep these auth examples aligned with the shared security severity ladder.
_AUTH_FILE = next(
    p
    for p in FLOORS
    if p.parts[-4] == "copilot-instructions" and p.name == "ai-review-auth.instructions.md"
)
_SECURITY_LADDER_FILE = _AUTH_FILE.parent / "ai-review-security.instructions.md"
_SEVERITY_SECTION_RE = re.compile(r"^### (\w[\w\s-]*)-severity flags\s*$", re.M)


def _severity_sections(text):
    """Map each `### <Severity>-severity flags` heading to the body text below it."""
    sections = {}
    headings = list(_SEVERITY_SECTION_RE.finditer(text))
    for i, m in enumerate(headings):
        start = m.end()
        end = headings[i + 1].start() if i + 1 < len(headings) else len(text)
        sections[m.group(1)] = text[start:end]
    return sections


@pytest.mark.parametrize(
    "finding,expected_severity,ladder_phrase",
    [
        pytest.param(
            "Sensitive values (tokens, passwords, MFA codes) passed to logging calls",
            "Critical",
            "a new log/error statement that interpolates a sensitive credential or secret",
            id="logging-secrets-is-critical",
        ),
        pytest.param(
            "Direct SQL queries in the authn path constructed via string concatenation",
            "High",
            "significant injection (SQL/command/template) with no mitigation",
            id="sql-injection-is-high",
        ),
    ],
)
def test_base_auth_severity_matches_the_shared_ladder(
    finding, expected_severity, ladder_phrase
):
    """auth.md must place each cross-checked finding under the severity
    section the shared ladder in `ai-review-security.instructions.md` assigns
    it, not a severity it copied by hand and let drift."""
    assert ladder_phrase in _SECURITY_LADDER_FILE.read_text(), (
        f"the shared ladder no longer contains {ladder_phrase!r}; "
        "update this cross-check to match its current wording"
    )
    sections = _severity_sections(_AUTH_FILE.read_text())
    found_in = [severity for severity, body in sections.items() if finding in body]
    assert found_in == [expected_severity], (
        f"{finding!r} found under {found_in} severity section(s) in auth.md, "
        f"expected exactly [{expected_severity!r}] per the shared ladder"
    )


# Keep script command-injection severity aligned with the shared ladder.
_SCRIPTS_FILE = next(
    p
    for p in FLOORS
    if p.parts[-4] == "copilot-instructions"
    and p.name == "ai-review-scripts.instructions.md"
)


@pytest.mark.parametrize(
    "finding,expected_severity,ladder_phrase",
    [
        pytest.param(
            "**Command injection** via unquoted user-controlled values passed to external",
            "High",
            "significant injection (SQL/command/template) with no mitigation",
            id="command-injection-is-high",
        ),
    ],
)
def test_base_scripts_severity_matches_the_shared_ladder(
    finding, expected_severity, ladder_phrase
):
    """scripts.md must place each cross-checked finding under the severity
    section the shared ladder in `ai-review-security.instructions.md` assigns
    it, not a severity it copied by hand and let drift."""
    assert ladder_phrase in _SECURITY_LADDER_FILE.read_text(), (
        f"the shared ladder no longer contains {ladder_phrase!r}; "
        "update this cross-check to match its current wording"
    )
    sections = _severity_sections(_SCRIPTS_FILE.read_text())
    found_in = [severity for severity, body in sections.items() if finding in body]
    assert found_in == [expected_severity], (
        f"{finding!r} found under {found_in} severity section(s) in scripts.md, "
        f"expected exactly [{expected_severity!r}] per the shared ladder"
    )


# CMS auth additions should defer CMS-identifier severity to the PHI ladder.
_AUTH_ADDITIONS_FILE = (
    ROOT
    / "copilot-instructions/profiles/cms-ars-5.1/instructions"
    / "ai-review-auth-additions.instructions.md"
)
_SECURITY_ADDITIONS_FILE = (
    _AUTH_ADDITIONS_FILE.parent / "ai-review-security-additions.instructions.md"
)


def test_profile_auth_cms_identifier_severity_defers_to_phi_ladder():
    """The auth-additions overlay should defer severity to the PHI ladder file."""
    assert "Real PHI" in _SECURITY_ADDITIONS_FILE.read_text(), (
        "the PHI ladder's CRITICAL anchor text is gone; "
        "update this cross-check to match its current wording"
    )
    text = _AUTH_ADDITIONS_FILE.read_text()
    assert "ai-review-security-additions.instructions.md" in text
    assert "likely synthetic" not in text, (
        "auth-additions overlay still glosses the PHI ladder as "
        "'(Critical when real, Medium when likely synthetic)', a split "
        "ai-review-security-additions.instructions.md's table does not define"
    )
