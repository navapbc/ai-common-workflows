"""Tests for hooks/protect-tests/protect-tests, run as Claude Code runs it: JSON on stdin, the
decision in the exit code, the reason on stderr."""

import json
import os
import pathlib
import subprocess
import sys

import pytest

HOOK = pathlib.Path(__file__).resolve().parents[2] / "hooks" / "protect-tests" / "protect-tests"
ALLOW = 0
REFUSE = 2
DEFAULT_ARGS = ("--allow-agent", "testing-agent", "--protect", "src/test/**")


def run_hook(project, stdin, args=DEFAULT_ARGS, project_dir_env=True):
    env = {key: value for key, value in os.environ.items() if key != "CLAUDE_PROJECT_DIR"}
    if project_dir_env:
        env["CLAUDE_PROJECT_DIR"] = str(project)
    return subprocess.run(
        [sys.executable, str(HOOK), *args], input=stdin, capture_output=True, text=True, env=env, check=False
    )


def call(project, tool, path, agent_type=None, cwd=None, key="file_path"):
    data = {
        "hook_event_name": "PreToolUse",
        "cwd": str(cwd or project),
        "tool_name": tool,
        "tool_input": {key: path},
    }
    if agent_type is not None:
        data["agent_type"] = agent_type
    return json.dumps(data)


@pytest.fixture
def project(tmp_path):
    (tmp_path / "src" / "test" / "java").mkdir(parents=True)
    (tmp_path / "src" / "main" / "java").mkdir(parents=True)
    (tmp_path / "src" / "test" / "java" / "A.java").write_text("class A {}\n")
    return tmp_path


def test_refuses_an_edit_of_a_test_file_by_a_plain_session(project):
    result = run_hook(project, call(project, "Edit", "src/test/java/A.java"))
    assert result.returncode == REFUSE
    assert "src/test/java/A.java" in result.stderr
    assert "fix the code" in result.stderr
    assert "stop and report" in result.stderr
    assert "shell command" in result.stderr


def test_lets_the_allowed_agent_edit_a_test_file(project):
    result = run_hook(project, call(project, "Edit", "src/test/java/A.java", agent_type="testing-agent"))
    assert result.returncode == ALLOW
    assert result.stderr == ""


@pytest.mark.parametrize("tool", ["Edit", "Write", "MultiEdit"])
def test_refuses_each_file_edit_tool(project, tool):
    assert run_hook(project, call(project, tool, "src/test/java/A.java")).returncode == REFUSE


def test_refuses_another_named_agent(project):
    result = run_hook(project, call(project, "Edit", "src/test/java/A.java", agent_type="Explore"))
    assert result.returncode == REFUSE


def test_refuses_a_write_that_creates_a_new_test_file(project):
    result = run_hook(project, call(project, "Write", "src/test/java/NewTest.java"))
    assert result.returncode == REFUSE
    assert "src/test/java/NewTest.java" in result.stderr


@pytest.mark.parametrize("agent_type", [None, "testing-agent", "Explore"])
def test_lets_every_agent_edit_production_code(project, agent_type):
    result = run_hook(project, call(project, "Edit", "src/main/java/A.java", agent_type=agent_type))
    assert result.returncode == ALLOW


def test_matches_an_absolute_path(project):
    result = run_hook(project, call(project, "Edit", str(project / "src" / "test" / "java" / "A.java")))
    assert result.returncode == REFUSE


def test_matches_a_path_that_reaches_the_test_tree_through_parent_folders(project):
    result = run_hook(project, call(project, "Edit", "src/main/../test/java/A.java"))
    assert result.returncode == REFUSE
    assert "src/test/java/A.java" in result.stderr


def test_resolves_a_relative_path_against_the_working_directory(project):
    result = run_hook(project, call(project, "Edit", "../test/java/A.java", cwd=project / "src" / "main"))
    assert result.returncode == REFUSE


def test_matches_through_a_symbolic_link_to_the_test_tree(project):
    (project / "alias").symlink_to(project / "src" / "test")
    result = run_hook(project, call(project, "Edit", "alias/java/A.java"))
    assert result.returncode == REFUSE


def test_matches_a_path_spelled_in_another_letter_case_where_the_file_system_ignores_case(project):
    if not (project / "SRC").exists():
        pytest.skip("this file system tells letter case apart, so the other spelling is another file")
    result = run_hook(project, call(project, "Edit", "SRC/Test/java/A.java"))
    assert result.returncode == REFUSE


def test_keeps_letter_case_apart_where_the_file_system_does(project):
    if (project / "SRC").exists():
        pytest.skip("this file system ignores letter case")
    result = run_hook(project, call(project, "Write", "SRC/Test/java/A.java"))
    assert result.returncode == ALLOW


@pytest.mark.parametrize("git_entry", ["file", "folder"])
def test_matches_a_test_file_in_a_git_work_tree_under_the_project(project, git_entry):
    work_tree = project / ".claude" / "worktrees" / "fix"
    (work_tree / "src" / "test" / "java").mkdir(parents=True)
    if git_entry == "file":
        (work_tree / ".git").write_text("gitdir: elsewhere\n")
    else:
        (work_tree / ".git").mkdir()
    path = str(work_tree / "src" / "test" / "java" / "A.java")
    result = run_hook(project, call(project, "Edit", path, cwd=work_tree))
    assert result.returncode == REFUSE
    assert "src/test/java/A.java" in result.stderr
    assert run_hook(project, call(project, "Edit", str(work_tree / "src" / "main" / "A.java"))).returncode == ALLOW


def test_a_nested_folder_that_is_no_git_work_tree_is_matched_from_the_project_root_only(project):
    nested = project / "samples" / "src" / "test"
    nested.mkdir(parents=True)
    assert run_hook(project, call(project, "Edit", str(nested / "A.java"))).returncode == ALLOW


def test_lets_a_path_outside_the_project_go_ahead(project, tmp_path_factory):
    outside = tmp_path_factory.mktemp("outside") / "src" / "test" / "A.java"
    result = run_hook(project, call(project, "Edit", str(outside)))
    assert result.returncode == ALLOW


def test_uses_the_working_directory_when_the_project_directory_is_not_set(project):
    result = run_hook(project, call(project, "Edit", "src/test/java/A.java"), project_dir_env=False)
    assert result.returncode == REFUSE


def test_refuses_a_notebook_edit_under_a_protected_path(project):
    result = run_hook(project, call(project, "NotebookEdit", "src/test/checks.ipynb", key="notebook_path"))
    assert result.returncode == REFUSE


def test_lets_a_tool_it_does_not_know_go_ahead(project):
    result = run_hook(project, call(project, "Read", "src/test/java/A.java"))
    assert result.returncode == ALLOW


def test_lets_input_with_no_file_path_go_ahead(project):
    data = {"cwd": str(project), "tool_name": "Edit", "tool_input": {"command": "ls"}}
    assert run_hook(project, json.dumps(data)).returncode == ALLOW
    assert run_hook(project, json.dumps({"cwd": str(project), "tool_name": "Edit"})).returncode == ALLOW


@pytest.mark.parametrize("stdin", ["", "not json", "[1, 2]"])
def test_lets_unreadable_input_go_ahead_with_a_warning(project, stdin):
    result = run_hook(project, stdin)
    assert result.returncode == ALLOW
    assert "not a JSON object" in result.stderr


@pytest.mark.parametrize(
    "args",
    [
        ("--allow-agent", "testing-agent", "--protect"),
        ("--protect", "src/test/**"),
        ("--allow-agent", "testing-agent"),
        ("--allow-agent", "testing-agent", "--protect", "src/test/**", "--unknown"),
    ],
)
def test_wrong_arguments_refuse_the_edit_and_say_what_to_correct(project, args):
    result = run_hook(project, call(project, "Edit", "src/main/java/A.java"), args)
    assert result.returncode == REFUSE
    assert "wrong arguments" in result.stderr
    assert "settings" in result.stderr


def test_applies_every_protected_pattern(project):
    args = ("--allow-agent", "testing-agent", "--protect", "src/test/**", "--protect", "**/*.feature")
    assert run_hook(project, call(project, "Edit", "src/test/java/A.java"), args).returncode == REFUSE
    assert run_hook(project, call(project, "Edit", "specs/login.feature"), args).returncode == REFUSE
    assert run_hook(project, call(project, "Edit", "top.feature"), args).returncode == REFUSE
    assert run_hook(project, call(project, "Edit", "src/main/java/A.java"), args).returncode == ALLOW


def test_a_single_star_does_not_cross_a_folder(project):
    args = ("--allow-agent", "testing-agent", "--protect", "src/test/*")
    assert run_hook(project, call(project, "Write", "src/test/A.java"), args).returncode == REFUSE
    assert run_hook(project, call(project, "Edit", "src/test/java/A.java"), args).returncode == ALLOW


def test_a_question_mark_matches_one_character_within_a_name(project):
    args = ("--allow-agent", "testing-agent", "--protect", "src/test/A?.java")
    assert run_hook(project, call(project, "Write", "src/test/AB.java"), args).returncode == REFUSE
    assert run_hook(project, call(project, "Write", "src/test/A.java"), args).returncode == ALLOW
    assert run_hook(project, call(project, "Write", "src/test/A/.java"), args).returncode == ALLOW


def test_a_folder_whose_name_only_starts_like_the_protected_one_is_not_protected(project):
    result = run_hook(project, call(project, "Write", "src/testing/A.java"))
    assert result.returncode == ALLOW


def test_the_refusal_names_the_allowed_agent(project):
    args = ("--allow-agent", "qa-writer", "--protect", "src/test/**")
    result = run_hook(project, call(project, "Edit", "src/test/java/A.java", agent_type="testing-agent"), args)
    assert result.returncode == REFUSE
    assert "'qa-writer'" in result.stderr
