"""Contract checks for validate_review_json marker/action behavior."""

import json
from pathlib import Path
import subprocess


ROOT = Path(__file__).resolve().parents[2]
VALIDATOR = ROOT / "engines/_common/harness/validate_review_json.py"


def _run_contract(marker, payload):
    return subprocess.run(
        ["python3", str(VALIDATOR), "review", marker],
        input=json.dumps(payload),
        capture_output=True,
        text=True,
        check=False,
    )


def test_request_changes_with_findings_is_accepted():
    result = _run_contract(
        "REQUEST_CHANGES",
        {
            "review_action": "REQUEST_CHANGES",
            "comments": [{"path": "src/app.py", "line": 3}],
        },
    )

    assert result.returncode == 0, result.stderr


def test_request_changes_without_findings_is_rejected():
    result = _run_contract(
        "REQUEST_CHANGES",
        {"review_action": "REQUEST_CHANGES", "comments": []},
    )

    assert result.returncode == 1
    assert "cardinality" in result.stderr
