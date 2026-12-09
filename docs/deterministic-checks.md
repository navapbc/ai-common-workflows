# Deterministic checks before AI test review

A guide for a Java and Maven project that already runs SonarQube on its pull
requests. It says how a person or an agent gets the three facts worth having
before anyone judges the tests of a change:

| Fact | Source |
|---|---|
| New static analysis findings | SonarQube's pull request analysis |
| New lines and branches that no test runs | SonarQube's coverage on new code |
| Wrong changes that no test would catch | Mutation testing with [PIT](https://pitest.org/), on only the classes the change touches |

Nothing here is a script or a workflow of this repo. The commands are examples,
and every value in angle brackets is a placeholder.

## Read a pull request's results from SonarQube

If the build already sends each pull request to SonarQube, the first two facts
exist and need no second tool. Read them where they are. A copy in a file goes
stale, and a second coverage figure competes with the one the quality gate uses.

Both routes below only read.

| What | SonarQube MCP server tool | Web API call |
|---|---|---|
| Gate status and conditions | `get_project_quality_gate_status` | `GET /api/qualitygates/project_status?projectKey=<key>&pullRequest=<number>` |
| Findings | `search_sonar_issues_in_projects`. It lists open and closed findings; add `issueStatuses: ["OPEN"]` for open ones, or `["FIXED"]` for those a later commit fixed | `GET /api/issues/search?components=<key>&pullRequest=<number>`. It lists open and closed findings; add `resolved=false` for open ones |
| Security hotspots | `search_security_hotspots` | `GET /api/hotspots/search?project=<key>&pullRequest=<number>` |
| Coverage on new code | `get_component_measures` with the metric keys below | `GET /api/measures/component?component=<key>&pullRequest=<number>&metricKeys=<keys>` |
| Files with uncovered new code | `search_files_by_coverage`, sorted by whole-file coverage | `GET /api/measures/component_tree?component=<key>&pullRequest=<number>&qualifiers=FIL&ps=500&metricKeys=new_uncovered_lines,new_uncovered_conditions` |
| Uncovered lines of one file | `get_file_coverage_details` with the file key `<key>:<path>` | `GET /api/sources/lines?key=<key>:<path>&pullRequest=<number>` |

Metric keys for coverage on new code: `new_coverage`, `new_line_coverage`,
`new_branch_coverage`, `new_lines_to_cover`, `new_uncovered_lines`,
`new_conditions_to_cover`, `new_uncovered_conditions`.

Things that are easy to get wrong:

- **Pass the pull request number as `pullRequest`**, never a branch name.
- **The web API returns a measure on new code under `period.value`**, not
  under `value`.
- **New lines.** The web API marks each line of a file with `isNew`. A new line
  that is not fully covered has `isNew` true and either `lineHits` 0, or
  `coveredConditions` lower than `conditions`. The MCP tool lists the uncovered
  and partly covered lines of the whole file and does not mark the new ones, so
  keep only the lines that are in the pull request's diff.
- **A finding that a later commit fixed** is still in both default lists, with
  the status `CLOSED`. Do not count it as open. The web API returns it with a
  `textRange` and no `line`.
- **Older servers** name two parameters differently: `componentKeys` in the
  issue search and `projectKey` in the hotspot search.
- **Read the figures on the day you need them.** SonarQube deletes a pull
  request's analysis some time after its last analysis, 30 days by default.

The web API takes a user token as the basic-auth user name with an empty
password. Keep the token in an environment variable and off the command line,
where other processes can read it. `curl` can take it from a config on standard
input:

```bash
printf 'user = "%s:"\n' "$SONARQUBE_TOKEN" | curl -s -K - "<server>/api/..."
```

An agent session needs a token that can browse the project, and no more. The
MCP server also offers tools that change the status of an issue or a hotspot;
reading needs neither.

## Run PIT on only the classes a change touches

PIT makes one small change at a time (a mutant) to the compiled code of a class
and runs the tests that cover it. A mutant that no test fails on has survived,
and it marks behavior that no test checks.

PIT's own advice is to run it often, against only the code that changed. The
open-source Maven plugin selects code by class, so "the code that changed"
becomes "the classes the change touches".

### One profile in `pom.xml`

Keep the configuration in a profile that does nothing unless it is named, so
the normal build is unchanged.

```xml
<profile>
  <id>mutation</id>
  <build>
    <plugins>
      <plugin>
        <groupId>org.pitest</groupId>
        <artifactId>pitest-maven</artifactId>
        <version><pitest-version></version>
        <configuration>
          <outputFormats>
            <outputFormat>HTML</outputFormat>
            <outputFormat>XML</outputFormat>
            <outputFormat>CSV</outputFormat>
          </outputFormats>
          <timestampedReports>false</timestampedReports>
          <excludedClasses>
            <excludedClass><same classes your coverage tool excludes></excludedClass>
          </excludedClasses>
        </configuration>
        <dependencies>
          <dependency>
            <groupId>org.pitest</groupId>
            <artifactId>pitest-junit5-plugin</artifactId>
            <version><plugin-version></version>
          </dependency>
        </dependencies>
      </plugin>
    </plugins>
  </build>
</profile>
```

- **Exclude what your coverage tool excludes**, so that both measures cover the
  same code. PIT's globs match class names (`*.config.*`, `*Exception`), not
  file paths.
- **A surefire `argLine` that refers to a JaCoCo property.** PIT reads
  surefire's `argLine`. If yours ends in something like `@{jacocoArgLine}`, that
  property is unset when only the PIT goal runs, and the run fails. Give the
  property an empty default in the profile's `<properties>`. JaCoCo still sets
  it in a normal build.
- **Try it on your JUnit version before you rely on it.** Run one small,
  well-tested class and check that the XML report holds mutants with
  `status='KILLED'` and a named killing test. A run in which no test ran also
  ends with a successful build.

### The class list comes from the git diff

Run this from the directory of the module's `pom.xml`, once for each module
the change touches.

```bash
base=<base-commit>
classes=$(git diff --name-only --relative --diff-filter=d "$base"...HEAD -- 'src/main/java/*.java' \
  | grep -v -e 'package-info\.java$' -e 'module-info\.java$' \
  | sed -e 's#^src/main/java/##' -e 's#\.java$##' -e 's#/#.#g' \
  | awk '{printf "%s%s,%s$*", sep, $0, $0; sep=","}')

if [ -z "$classes" ]; then
  echo "No production class changed; PIT skipped."
else
  mvn test-compile
  mvn -Pmutation org.pitest:pitest-maven:mutationCoverage "-DtargetClasses=$classes"
fi
```

- **Each class is named twice**, plain and with `$*`, so that its nested and
  anonymous classes are included. `Foo*` is the wrong glob: it also matches
  `FooBar`. A plain `Foo` alone leaves the nested classes out.
- **`--relative`** makes git print paths from the current directory. Without
  it, a module that is not at the root of the repository gives class names
  that start with the module's path, and PIT finds none of them.
- **Quote the list.** On a command line typed by hand, put it in single quotes
  so that the shell passes `$*` through.
- **Never pass an empty list.** With an empty `targetClasses` PIT mutates
  every class of the module and the build succeeds, so the result looks like
  the score of the change. When the change touches no production class, say so
  and skip the run, as the block does. A list that is not empty and matches no
  class fails with "No mutations found".
- **PIT chooses the tests by coverage.** That first phase runs the whole test
  suite once. `-DtargetTests=<fully.qualified.TestClass>` limits it to the
  tests you name. A simple class name matches no test, and every mutant then
  has the status `NO_COVERAGE`.
- **Tests that an environment variable turns on** run in PIT when the caller's
  shell exports the variable, and stay off when it does not. Two runs then
  differ for a reason that is not the change. To hold the test set still, set
  the variable in the profile with PIT's `environmentVariables` setting. A
  mutant that only a test left off would catch has the status `SURVIVED` when
  another test runs its line, and `NO_COVERAGE` when none does.
- As of `pitest-maven` 1.30 the plugin has no goal that takes the changed files
  from version control. The class list above is the way in.

### Read the result from PIT's own output

The console ends with a summary: line coverage of the mutated classes, the
number of mutants generated and killed with the mutation score, the number of
mutants with no coverage with the test strength, and the total time.

- **Mutation score** is killed mutants out of all mutants.
- **Test strength** is killed mutants out of the mutants that some test covers.
  It leaves the uncovered ones out.

The reports are in `target/pit-reports`. With `timestampedReports` off, each
run writes to the same files, and a run that fails leaves the reports of the
run before it. Move or delete the folder before a run whose result you will
read. `mutations.csv` has no header. Its
columns are source file, class, mutator, method, line, status, and the killing
test or `none`. The rows with status `SURVIVED` or `NO_COVERAGE` are the list a
reviewer wants: each names a class, a method and a line where a wrong change
would pass.

## Compare before and after

A score for a class means little alone. Run PIT twice, on the same classes:
once at the base commit and once at the change. A class the change adds has no
"before".

A change holds the line when the score of its changed classes is the same or
higher than at the base commit. The same comparison works for tests an agent
wrote: the score before the tests and after.

## What the score does not show

- **A small change in a large class** barely moves the class score. Read the
  surviving mutants' line numbers against the diff.
- **A survivor is not always a missing test.** Some mutants do not change what
  the code does, and no test can kill those.
- **Mutants that only an integration test kills** show as `SURVIVED` or
  `NO_COVERAGE` when those tests are off.
- **A timeout counts as detected.** A mutant that makes a test hang is reported
  as `TIMED_OUT`, not as survived.
- **Two runs on different toolchains** (JDK, test framework, PIT version) are
  not strictly comparable. Record the versions with the figures.

## In CI

If mutation testing runs in the pull request check, three choices keep it from
becoming a burden:

- **Report first, gate later.** A stage that only reports cannot block a merge
  on a number nobody has calibrated.
- **A time budget, as a plain timeout.** PIT has no setting for total run time
  and writes its reports when a run ends, so a run stopped at the budget has no
  score. Report that as "over budget, no score". Never skip it without a record.
- **Put the result where the reviewer already looks.** One pull request comment,
  updated in place and built from PIT's summary lines and the surviving rows of
  its CSV report, can be read by a person and by an agent with the `gh` CLI.
