<!-- markdownlint-disable MD024 -->
# Continuous Integration

## Flutter CI

The workflow is defined in [flutter-ci.yml](../.github/workflows/flutter-ci.yml).

It checks the Flutter application in `frontend/`.

### Triggers

The workflow runs on every push and when a pull request is opened, reopened, or updated.

Push checks provide early feedback. Pull request checks help the team review changes before merging.

### Environment

The workflow runs on `ubuntu-latest` and uses Flutter `3.47.7` from the stable channel.

### Flutter Checks

The workflow contains two jobs:

#### Static analysis

1. Install dependencies with `flutter pub get`.
2. Generate an HTML static analysis report using Hyena Dart.
3. Run Flutter's built-in analyzer with `flutter analyze --no-fatal-infos`.
4. Upload the Hyena Dart HTML report.

Hyena Dart and Flutter Analyzer are separate analysis tools. The uploaded HTML report contains Hyena Dart findings, while Flutter Analyzer findings are available in the GitHub Actions job logs.

#### Testing and coverage

1. Install dependencies with `flutter pub get`.
2. Run tests and collect coverage with `flutter test --coverage`.
3. Generate an HTML coverage report and upload the coverage files.

### Flutter analyzer policy

Hyena Dart just generates an additional report, its findings are not configured as a CI quality gate.

Flutter Analyzer uses the Flutter recommended lints ruleset provided by the flutter_lints package, along with additional project-specific lint rules configured in analysis_options.yaml.

Info-level findings remain visible in the CI logs but do not fail the workflow. Warnings and errors still cause the analysis step to fail.

This allows the team to address existing style suggestions separately while keeping checks for warnings and errors active.

### Flutter Results

Open the repository's Actions tab and select a Flutter CI run. Select the `flutter-check` job to view the logs for each step.

To view Hyena Dart findings, download the `flutter-static-analysis-report` artifact and extract the ZIP file. Open `analysis-report.html` in a browser.

For a successful run, download the `flutter-coverage` artifact and extract the ZIP file. Open `html/index.html` in a browser to view the coverage report.

Coverage shows which recorded lines were executed by tests.
It does not prove that the code is correct or that every scenario has been tested.

## Backend CI

The workflow is defined in [backend-ci.yml](../.github/workflows/backend-ci.yml).

It builds, analyzes, and tests the Java backend in `backend/`.

### Triggers

The workflow runs on pushes and when pull requests are opened, reopened, or updated.

### Test environment

The workflow runs on `ubuntu-latest` and uses Temurin Java `21`.

It starts a temporary PostgreSQL `17` database with PostGIS for testing.
The backend connects to this database using environment variables.

Flyway applies the initial schema migration when the database is empty, and Hibernate validates the resulting schema. The test job does not drop the schema on shutdown.

### Backend Checks

1. Run PMD static analysis using `./mvnw -B clean site`.
2. Upload the generated PMD analysis reports.
3. Build and test the backend with `bash ./mvnw --batch-mode verify`.
4. Collect coverage with JaCoCo and generate reports during the `verify` phase.
5. Upload test reports from `backend/target/surefire-reports/`, even if tests fail.
6. Upload coverage reports from `backend/target/site/jacoco/` after a successful build.

### Backend analyzer policy

PMD generates static analysis reports using seven configured rule categories: Best Practices, Code Style, Design, Error Prone, Multithreading, Performance, and Security.

PMD findings are reported for developer review but do not currently act as a build-failing quality gate.

### Backend Results

Open the repository's Actions tab and select a Backend CI run.
Select the `backend-check` job to view the logs for each step.

To view PMD static analysis findings, download the `pmd-analysis-report` artifact and extract the ZIP file. Open the generated PMD HTML report `site/pmd.html` in a browser. The PMD XML report is also included when generated.

Download the `backend-test-reports` artifact and extract the ZIP file.
Open the `.txt` report to see the test count, failures, errors, and skipped tests.

For a successful run, download the `backend-coverage` artifact and extract the ZIP file. Open `index.html` in a browser to view the JaCoCo coverage report.

If the build fails before reports are generated, check the workflow logs.

## Flutter Integration Tests

The workflow is defined in [flutter-integration.yml](../.github/workflows/flutter-integration.yml).

It runs on every push and when a pull request is opened, reopened, or updated.

### Integration Test Environment

The workflow runs on `ubuntu-latest` with Flutter `3.47.7`, Chrome, and a compatible ChromeDriver.

Chrome runs in headless mode in CI.

### Integration Checks

1. Start ChromeDriver on port `4444`.
2. Run registration page and input validation tests.
3. Run registration response tests with a local mock backend.
4. Run email verification tests with a mock backend, covering incorrect codes and successful verification.

The tests use a mock backend and do not verify the real backend, database, or email delivery.
