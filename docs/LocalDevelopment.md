# Local developer setup

This guide uses Windows PowerShell to run the GoBison backend and Flutter web app locally.

## Prerequisites

- JDK 21 for the Spring Boot backend. The backend includes the Maven wrapper.
- Flutter SDK 3.47.7 for the frontend. Flutter includes the Dart SDK.
- Google Chrome to run the web app.
- PostgreSQL with the PostGIS extension for the backend database.

## Configure the backend

From the repository root, create your local configuration file:

```powershell
if (-not (Test-Path .\backend\local.properties)) {
    Copy-Item .\backend\local.properties.example .\backend\local.properties
}
```

Open `backend/local.properties` and set the connection details for your local PostgreSQL database:

- `SUPABASE_DB_URL` is the JDBC connection URL. For example, `jdbc:postgresql://127.0.0.1:55433/gobison_dev` connects to a database named `gobison_dev` through Windows port `55433` (PostgreSQL listens on port `5432` inside the container). Use the port and database name from your setup.
- `SUPABASE_DB_USERNAME` and `SUPABASE_DB_PASSWORD` are the username and password for that database.
- Set `MAIL_PASSWORD` if you want to test sending verification emails.

Keep your credentials in `backend/local.properties`. Git ignores this file.

## Prepare a local database

If you already have an initialized local GoBison database, skip to [Run the app locally](#run-the-app-locally).

For a fresh database, start Docker Desktop. In `backend/local.properties`, set the JDBC URL to `jdbc:postgresql://127.0.0.1:55433/gobison_dev`, the username to `gobison_dev`, and a password of your choice. Run the following blocks in order from the repository root, in the same PowerShell terminal.

### Start PostgreSQL

```powershell
$container = 'gobison-dev-db'
$dbPassword = Read-Host 'Enter the local database password you chose'
docker run -d --name $container -p '127.0.0.1:55433:5432' `
    -e POSTGRES_DB=gobison_dev -e POSTGRES_USER=gobison_dev `
    -e "POSTGRES_PASSWORD=$dbPassword" postgis/postgis:17-3.7
if ($LASTEXITCODE -ne 0) { throw 'Could not start the database container.' }

for ($i = 0; $i -lt 60; $i++) {
    docker exec $container pg_isready -q -h 127.0.0.1 -U gobison_dev -d gobison_dev
    if ($LASTEXITCODE -eq 0) { break }
    Start-Sleep -Seconds 1
}
if ($LASTEXITCODE -ne 0) { throw 'Database did not become ready.' }
```

### Initialize the schema

Run this block once for the fresh database. The first test starts Spring with Hibernate schema updates enabled. After the SQL migrations install the cancellation triggers, the second run checks the finished schema using `validate`.

```powershell
$ErrorActionPreference = 'Stop'
$OutputEncoding = [Text.UTF8Encoding]::new($false)

function Invoke-LocalSql([string]$first, [string[]]$files) {
    $sql = @($first)
    foreach ($file in $files) {
        $sql += Get-Content -LiteralPath $file -Raw -Encoding UTF8
    }
    ($sql -join "`n") |
        docker exec -i $container psql -X -q -U gobison_dev -d gobison_dev --single-transaction -v ON_ERROR_STOP=1 -f -
    if ($LASTEXITCODE -ne 0) { throw 'Database setup failed.' }
}

function Test-LocalSchema([string]$mode) {
    Push-Location .\backend
    try {
        .\mvnw.cmd '-Dspring.datasource.url=jdbc:postgresql://127.0.0.1:55433/gobison_dev' `
            '-Dspring.datasource.username=gobison_dev' `
            "-Dspring.jpa.hibernate.ddl-auto=$mode" `
            '-Dtest=RideRequestParticipantsTest#ownerAloneDoesNotCountAsAnotherParticipant' test
        if ($LASTEXITCODE -ne 0) { throw "Schema check failed during $mode." }
    } finally {
        Pop-Location
    }
}

$baseFiles = @(
    'backend/src/main/resources/db/manual/register_account_schema.sql'
    'backend/src/test/resources/ci_ride_agreements_schema.sql'
    'backend/src/main/resources/db/manual/livechat_schema.sql'
)
Invoke-LocalSql 'CREATE EXTENSION IF NOT EXISTS postgis; CREATE TABLE public.users (email varchar(255) PRIMARY KEY);' $baseFiles
Test-LocalSchema 'update'

$migrations = @(git ls-files -- 'backend/db/migrations/*.sql' | Sort-Object)
if ($LASTEXITCODE -ne 0 -or $migrations.Count -eq 0) { throw 'Could not find migrations.' }
Invoke-LocalSql '' $migrations
Test-LocalSchema 'validate'
```

Both test runs should finish with `BUILD SUCCESS`. For later sessions, use `docker start gobison-dev-db` if you stopped the container, then start the app as described below.

## Run the app locally

Once your local database contains the GoBison tables and `backend/local.properties` points to it, open PowerShell at the repository root.

### Start the backend

```powershell
cd backend
.\mvnw.cmd spring-boot:run
```

Wait for `Started BackendApplication` in the terminal. Leave this terminal open while using the app. The backend listens on port `8080`.

### Start the frontend

Open a second PowerShell terminal at the repository root.

```powershell
cd frontend
flutter pub get
flutter run -d chrome --web-hostname=127.0.0.1 --web-port=3000 --dart-define=API_BASE_URL=http://127.0.0.1:8080
```

Chrome opens GoBison at `http://127.0.0.1:3000`. The app sends API requests to the backend on port `8080`.

## Run tests

To run the backend ride retrieval tests, open PowerShell at the repository root and run:

```powershell
cd backend
.\mvnw.cmd '-Dtest=RideRetrievalTest' test
```

These tests use mocked repositories and can run without a database. Maven prints `BUILD SUCCESS` when they pass.

To run the frontend tests, open PowerShell at the repository root and run:

```powershell
cd frontend
flutter pub get
flutter test
```
