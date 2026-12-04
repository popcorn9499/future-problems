# Static Analysis Report

This sprint, our team integrated static analysis into our development pipeline, with analysis being run on both the frontend (flutter analyze) and backend (PMD).

## Tools and where they run

Static analysis runs automatically in GitHub Actions on every push and pull request, for both the Java backend and the Flutter frontend.

|  | Backend | Frontend |
| --- | --- | --- |
| Tool | PMD 7.17.0 (Maven) | `flutter analyze`, plus hyena\_dart for dead code and complexity |
| Workflow | [`backend-ci.yml`](https://github.com/popcorn9499/future-problems/blob/master/.github/workflows/backend-ci.yml), job `backend-check` | [`flutter-ci.yml`](https://github.com/popcorn9499/future-problems/blob/master/.github/workflows/flutter-ci.yml), job `flutter-analyze` |
| Rules | PMD ruleset covering code style, design, error prone, best practices, multithreading and performance | `flutter_lints` plus project rules: `avoid_dynamic_calls`, `unawaited_futures`, `close_sinks`, `cancel_subscriptions`, `directives_ordering`, `require_trailing_commas` and others |
| Output | PMD XML and HTML site report | CI log (text) and `analysis-report.html` artifact |
| Pinned versions | PMD 7.17.0 | Flutter 3.47.7 (stable) |

For the frontend, flutter analyze reports lint-rule findings at info, the lowest severity, while real problems like compile errors show up as warnings or errors. The job runs `flutter analyze --no-fatal-infos`, so warnings and errors fail the build and infos are logged without blocking merges.

PMD runs in report-only mode. It generates the report on every build but doesn't fail the build, so we review its findings from the report. `flutter analyze` is stricter and it fails the build on any warning or error.

## Reports

### Backend report

See the artifact titled `pmd-analysis-report` in this [recent backend CI run](https://github.com/popcorn9499/future-problems/actions/runs/47235457437)

- `pmd-analysis-report` contains `pmd.xml` and a subfolder titled `site` that contains the html reports

- Download, unzip, and open `site/pmd.html` in a browser

### Frontend reports

See the artifact titled `flutter-static-analysis-report` in this [recent Flutter CI run](https://github.com/popcorn9499/future-problems/actions/runs/47235457485)

- This artifact contains the Hyena Dart report for dead code and complexity
- Download, unzip, and open `analysis-report.html` in a browser

See the `flutter-analyze` job in this [recent Flutter CI run](https://github.com/popcorn9499/future-problems/actions/runs/47235457485/job/144713247218)

- Click on the `analyze code` section to see the findings

## Most significant finding & fixes

### Backend findings and fixes

When looking at the PMD analysis, we treated PMD priority 1 and 2 findings as high findings.

The highest-severity finding in all reports is a priority 1 PMD warning `ConstructorCallsOverridableMethod` about two backend classes, `RideOfferEntity` and `RideRequestEntity`.

When a new ride offer or request is created, the constructor calls another method, `updateDetails`, to fill in the fields. If a future class extended one of these and replaced that method, the replacement could run before the new class was ready, which causes confusing bugs. Currently, nothing extends either class so this can't happen as of right now. So as our project currently stands, the risk is quite low.

Although the risk is low for our project, we still made the fix as it was quite easy. We fixed this by moving the field-filling code out of `updateDetails` into a new private method, `applyDetails`, and having both the constructor and `updateDetails` call it. The constructor no longer calls a method a subclass could override, so the warning is gone. Behavior is unchanged: `updateDetails` still exists for the repositories that call it when a ride is edited, and our entity mapping tests still pass.

We didn't just mark `updateDetails` as final, even though that would also have fixed the warning. Our repositories load these entities in a way that likely would have been fine, but Hibernate, the library that manages our database objects, can swap an entity for a stand-in copy, and it can't do that safely when a method is final. The JPA rules say entity methods shouldn't be final, so we followed them rather than depend on how the entities happen to be loaded today.

See the commits containing the fix [here](https://github.com/popcorn9499/future-problems/commit/705c719f5f04877dc214189a7745c95e9ba0543d) and [here](https://github.com/popcorn9499/future-problems/commit/3a038ae5f9e912e2635ee355dc60e30d860b610d).

We also had a priority 2 `GuardLogStatement` finding in `EmailService`.java.

PMD flagged an error log in `EmailService.java` that called `e.getMessage()` inside the log line. Java runs that call every time, even when error logging is switched off, so PMD asks us to check first or avoid the extra work. The call was also pointless, because passing the exception as the last argument already logs its message and stack trace, so the message was being printed twice. We removed the `e.getMessage()` argument to fix this issue. The log now shows the same information once, and PMD no longer flags it.

See the commit containing the fix [here](https://github.com/popcorn9499/future-problems/commit/3a00cd76a8d44a67d79580e2aeddb3c1ac52a405).

### Frontend findings and fixes

None of the frontend findings were high priority/severity and there were no warnings or errors.

We did fix the `unawaited_futures` findings in `map_page.dart`, `session_service.dart`, and `pending_join_requests_dialog.dart`. When code starts a background task and doesn't wait for it, any error in that task can get lost, and the code after it may run before the task has finished. The analyzer flagged four places where we did this. In three we added `await` so the code now waits for the task to finish. In the fourth, the task is meant to run in the background, so we marked it with `unawaited(...)`.

See the commit with the fix [here](https://github.com/popcorn9499/future-problems/commit/b7af6e1ce7a125f5862d56adce793b6aeaef7bac).

## Rejected findings & false positives

### Backend

A priority 1 PMD finding we are rejecting was `FieldNamingConventions` on `logger` in `EmailService.java`.

PMD wants fields that are static final written in capitals, like `LOGGER`. Our field is called `logger`, which is the usual way to name a logger in Java. This is only about how the name looks and doesn't change how the code behaves, so we left it as it is.

Two of the priority 2 PMD findings were not real problems. The rule was `ImplicitFunctionalInterface`, found in both `Geocoder.java` and `RideAgreementSummaryRepository.java`.

PMD flags any interface with just one method, because that kind of interface could be written as a short inline function. Each interface has one method for now but is never used as a lambda, and could gain more methods in the future. Therefore, we instead suppressed the warning with a comment explaining why (commit can be seen [here](https://github.com/popcorn9499/future-problems/commit/dadb5d7fce4ff073024f26ed075ede5a41c59ef5)).

### Frontend

We decided not to address the frontend findings (other than unawaited futures) as they were all low priority and mostly style issues. There were a couple of findings that could be considered worth fixing but we decided against it, for the following reasons:

- `avoid_dynamic_calls`: places where we read values from server responses without checking their type. Most are in the login and map code, where a bad response is caught by a try/catch and shown as an error message instead of crashing. Changing this code close to the deadline risked adding new bugs

- `deprecated_member_use`: we are using `TickerMode.of` which is deprecated, but still works. CI uses a fixed Flutter version, so it won't break until we upgrade
