# Static Analysis Report
This sprint, our team integrated static analysis into our development pipeline, with analysis being run on both the frontend and backend.

## Tools and where they run

Static analysis runs automatically in GitHub Actions on every push and pull request, for both the Java backend and the Flutter frontend.

|  | Backend | Frontend |
| --- | --- | --- |
| Tool | PMD 7.17.0 (Maven) | `flutter analyze`, plus hyena\_dart for dead code and complexity |
| Workflow | [`backend-ci.yml`](https://github.com/popcorn9499/future-problems/blob/master/.github/workflows/backend-ci.yml) | [`flutter-ci.yml`](https://github.com/popcorn9499/future-problems/blob/master/.github/workflows/flutter-integration.yml), job `flutter-analyze` |
| Rules | PMD ruleset covering code style, design, error prone, best practices, multithreading and performance | `flutter_lints` plus project rules: `avoid_dynamic_calls`, `unawaited_futures`, `close_sinks`, `cancel_subscriptions`, `directives_ordering`, `require_trailing_commas` and others |
| Output | PMD XML and HTML site report | CI log (text) and `analysis-report.html` artifact |
| Pinned versions | PMD 7.17.0 | Flutter 3.47.7 (stable) |

Lint rules report at info severity by default, while analyzer warnings and errors come from the compiler and can occur in any run. This run produced only infos, because the code compiles cleanly and has no analyzer warnings. The job runs flutter analyze --no-fatal-infos, so warnings and errors fail the build and infos are logged without blocking merges. \[TODO: confirm PMD's failure behavior, e.g. whether it fails on priority 1-2 or only reports.\]

## Reports: 

### Backend:

See the artifact titled 'pmd-analysis-report' in this [recent backend CI run](https://github.com/popcorn9499/future-problems/actions/runs/47007662137) 

- pmd-analysis-report contains pmd.xml and a subfolder titled 'site' that contains the html reports
- Download, unzip, and open site/pmd.html in a browser

### Frontend:

See the artifact titled flutter-static-analysis-report in this [recent Flutter CI run](https://github.com/popcorn9499/future-problems/actions/runs/47007662045)

- This artifact contains the hyena_dart report for dead code and complexity
- Download, unzip, and open analysis.html in a browser

See the flutter-analyze job in this [recent Flutter CI run](https://github.com/popcorn9499/future-problems/actions/runs/47007662045/job/143917022012)

- Click on the 'analyze code' section to see the findings

## Most significant finding

The highest-severity finding in either report is a PMD warning about two backend classes, `RideOfferEntity` and `RideRequestEntity` (rule `ConstructorCallsOverridableMethod`, priority 1).

When a new ride offer or request is created, the constructor calls another method, `updateDetails`, to fill in the fields. If a future class extended one of these and replaced that method, the replacement could run before the new class was ready, which causes confusing bugs. Currently, nothing extends either class so this can't happen as of right now. So as our project currently stands, the risk is quite low.

Although the risk is low for our project, we still made the fix as it was quite easy. We fixed this by moving the field-filling code out of `updateDetails` into a new private method, `applyDetails`, and having both the constructor and updateDetails call it. The constructor no longer calls a method a subclass could override, so the warning is gone. Behavior is unchanged: `updateDetails` still exists for the repositories that call it when a ride is edited, and our entity mapping tests still pass.

We didn't just mark `updateDetails` as final, even though that would also have fixed the warning. Our repositories load these entities in a way that likely would have been fine, but Hibernate, the library that manages our database objects, can swap an entity for a stand-in copy, and it can't do that safely when a method is final. The JPA rules say entity methods shouldn't be final, so we followed them rather than depend on how the entities happen to be loaded today.

## Other fixes

Since PMD defines priority 1 and 2 as high priority, we also fixed any other applicable priority 1 and priority 2 findings.

1. GuardLogStatement (EmailService.java:35): fixed by removing redundant e.getMessage() argument from line 35 [TODO: add link to commit]