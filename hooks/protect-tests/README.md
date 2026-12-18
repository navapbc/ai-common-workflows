# protect-tests

A Claude Code hook that refuses an edit of a test file unless the testing agent makes it.

Once tests exist, the agent that writes the code must not change them. When a test fails, a coding agent that may edit it can get a pass by changing the expected result, and the test then proves nothing. An instruction in a prompt is advice that an agent may not follow. A hook runs on every tool call.

## What it does

Claude Code runs the script before each `Edit`, `Write`, `MultiEdit` and `NotebookEdit` tool call. The script lets the call go ahead unless both of these hold:

- The file is under a protected path, such as `src/test/**`.
- The calling agent is not the allowed one, such as `testing-agent`.

A refused agent is told why, and what to do instead:

```
Refused: src/test/java/OrderTest.java is a protected test file, and only the agent 'testing-agent'
may change it. If a test fails, fix the code. If the test itself is wrong, stop and report that to
the person you work for, so that 'testing-agent' or a person changes it. Do not change this file
another way, such as a shell command.
```

## Install

The hook is opt-in. It needs `python3`, 3.9 or later, and nothing else.

1. Copy `protect-tests` to a place outside the repos it protects, for example `~/.claude/hooks/protect-tests`, and keep it executable.
2. Install the [testing agent](../../agents/README.md), which is the agent the hook lets through.
3. Add the hook to your Claude Code settings. Use `.claude/settings.local.json` in one checkout to try it, or `~/.claude/settings.json` for every project:

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Edit|Write|MultiEdit|NotebookEdit",
        "hooks": [
          {
            "type": "command",
            "command": "~/.claude/hooks/protect-tests --allow-agent testing-agent --protect 'src/test/**'"
          }
        ]
      }
    ]
  }
}
```

| Argument | Meaning |
|---|---|
| `--allow-agent <name>` | The one agent that may change the protected files. |
| `--protect <pattern>` | A path pattern relative to the project root. `**` matches across folders, `*` and `?` within one name. Repeat the argument for more patterns, for example `--protect 'src/test/**' --protect '**/*.feature'`. In a repo with several modules use `'**/src/test/**'`. |

The project root is `CLAUDE_PROJECT_DIR`, which Claude Code sets for a hook, and the session's working directory when it is not set. A file outside the project root is never refused.

Two things about how a path is matched:

- **Git work trees under the project root.** A work tree such as `.claude/worktrees/<name>` is a second copy of the project. A file in it is also matched from the work tree's own root, so `src/test/**` holds there too.
- **Letter case.** Where the file system treats `src/test` and `SRC/Test` as one folder, as macOS and Windows do by default, the match ignores letter case.

## When the hook itself fails

- **Wrong arguments in the hook's command.** The hook cannot tell what to protect, so it refuses every file edit and says that the command in the settings has to be corrected. A guard that let every edit through would look like one that works.
- **Input it cannot read, or an error inside the script.** The tool call goes ahead. Claude Code treats every exit code other than 2 as a hook error that does not stop the call.

## How it tells the agents apart

Claude Code puts an `agent_type` field in the hook's input when the tool call comes from a sub-agent, or from a session that was started with `claude --agent <name>`. The field holds the agent's name. A plain session sends no such field.

So the testing agent has to run under its name, in one of two ways:

- A person starts it as its own session: `claude --agent testing-agent`.
- Another session delegates to the `testing-agent` sub-agent.

Every other caller is treated as a coding agent: a plain session, and a sub-agent of any other name. A session that only coordinates other agents is a plain session, so it is refused too.

Checked with Claude Code 2.1.348: the input of a plain session had no `agent_type`, and the input of a `testing-agent` sub-agent and of a session started with `--agent testing-agent` both had `agent_type` set to `testing-agent`. Check again after a Claude Code upgrade, because the hook lets nobody through, or the wrong agent, if the field changes.

## When a test really has to change

A requirement changed, an interface changed during coding, or a test expects the wrong result. The coding agent stops and reports it. The engineer then starts the testing agent, or changes the test by hand. The change shows in the pull request like any other.

## What it leaves open

The hook slows down a mistake. It does not stop someone who means to get around it.

- **Shell commands.** A command that rewrites a file (`sed -i`, a redirect, `git checkout`) is a `Bash` tool call, and the hook does not see inside it. The refusal message says not to do this, and that is advice.
- **A plain session that is asked to write tests.** It is refused like a coding agent. Start the testing agent with `claude --agent testing-agent`.
- **A session that tells the testing sub-agent what to change.** The hook checks who makes the edit, not who asked for it. The risk is highest when the session that wrote the code starts the testing agent. Read the task message it wrote when a test changed in the same session as the code.
- **The name is the only identity.** An agent definition with the allowed name and other instructions passes.
- **A work tree outside the project root.** A file there is outside the project, and is never refused.
- **Other tools.** It covers Claude Code only, and only where an engineer installed it. An edit from an IDE, another agent or a person does not pass through it.
- **Refactors that change a signature.** A coding agent that renames a method cannot update the tests that call it. It has to stop and hand them to the testing agent.

A check on the pull request that flags removed, disabled or weakened tests covers every author and every tool. The hook acts earlier, at the moment of the edit, and complements that check.

## Test

```sh
python3 -m pytest tests/python/test_protect_tests.py -q
```
