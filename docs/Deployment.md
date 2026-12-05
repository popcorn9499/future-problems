# Deployment

GoBison is hosted at [gobison.popicraft.net](https://gobison.popicraft.net) on a Hetzner VPS.

Test site hosted at [test.gobison.popicraft.net](https://test.gobison.popicraft.net) now now live

## Target server environment

The table describes the intended state after the container cutover; verify the current VPS configuration before applying it.

| Component | Version / purpose |
| --- | --- |
| Ubuntu | 24.04 |
| Docker Compose | Runs the Flutter web frontend and Spring Boot backend |
| Supabase | Hosts the PostgreSQL database; backend connects over TLS using Supabase's session pooler |
| Apache | Retains ports 80/443, TLS certificates, and reverse proxy routing to loopback-only containers |

## Local development

Install Java 21, Flutter 3.47.7 (stable), and PostgreSQL/PostGIS 17. On startup, Flyway creates the schema on an empty database; Hibernate validates it afterwards.

1. Copy `backend/local.properties.example` to `backend/local.properties`. Set `SUPABASE_DB_URL`, `SUPABASE_DB_USERNAME`, and `SUPABASE_DB_PASSWORD` for your PostgreSQL database, and set `MAIL_PASSWORD` to the Gmail SMTP app password. This file is git-ignored; do not commit credentials.
2. Build the backend JAR:

   ```sh
   cd backend
   ./mvnw --batch-mode package
   ```

3. Run the JAR in a separate terminal. The local backend listens on port 8080 by default:

   ```sh
   cd backend
   java -jar target/backend-0.0.1-SNAPSHOT.jar
   ```

4. Run the Flutter web app in another terminal:

   ```sh
   cd frontend
   flutter pub get
   flutter run -d chrome --web-port=3000
   ```

The frontend uses `http://localhost:8080` as its default API URL. Override it with `--dart-define=API_BASE_URL=<url>` if needed.

### Set up PostgreSQL/PostGIS locally with Docker

Use a local PostgreSQL 17 container with PostGIS when you need a complete database instead of Supabase. This setup is for development and testing only.

From the repository root, start a new database:

```sh
docker run -d --name gobison-postgres \
  -e POSTGRES_DB=gobison \
  -e POSTGRES_USER=gobison \
  -e POSTGRES_PASSWORD=gobison \
  -p 127.0.0.1:5433:5432 \
  -v gobison-postgis-data:/var/lib/postgresql/data \
  postgis/postgis:17-3.5
```

Start the backend against this empty database. Flyway enables PostGIS and creates the users, ride, agreement, chat, and review tables on first startup.

Configure `backend/local.properties` for the local database:

```properties
SUPABASE_DB_URL=jdbc:postgresql://127.0.0.1:5433/gobison
SUPABASE_DB_USERNAME=gobison
SUPABASE_DB_PASSWORD=gobison
MAIL_PASSWORD=<gmail-app-password>
```

The backend expects `ddl-auto=validate`; use a new Flyway migration for schema changes rather than changing the schema by hand. Verify the database and PostGIS extension:

```sh
docker exec gobison-postgres psql -U gobison -d gobison \
  -c "SELECT postgis_full_version();"
docker exec gobison-postgres psql -U gobison -d gobison \
  -c "\dt"
```

The container is isolated on `127.0.0.1:5433` and is not used by the Dockerized frontend/backend Compose stack unless its environment variables point to `jdbc:postgresql://host.docker.internal:5433/gobison` (or a Docker-network database service).

To stop and restart the database without deleting data:

```sh
docker stop gobison-postgres
docker start gobison-postgres
```

For an existing, non-empty database, Flyway's `baseline-on-migrate` setting records the current schema as the initial baseline instead of running the initial schema migration. Confirm the schema is already current before starting the application against it. Back up important data first.

To delete the local database container and its data:

```sh
docker rm -f gobison-postgres
docker volume rm gobison-postgis-data
```

Application schema is managed by Flyway migrations in `backend/src/main/resources/db/migration/`. The older SQL files in `backend/db/migrations/` are historical manual migrations and are not run by Flyway.

## Dockerized local testing

Use Docker Compose to test the frontend and backend together in containers. Use a non-production Supabase project with the GoBison schema already prepared.

1. Copy the local Compose configuration:

   ```sh
   cp deploy/.env.local.example deploy/.env.local
   ```

   Set `SUPABASE_DB_URL` to the project's session-pooler JDBC URL with `sslmode=require`, and set `SUPABASE_DB_USERNAME`. Do not include the database password in the URL.

2. Create the two credential files in `deploy/secrets/`:

   ```sh
   mkdir -p deploy/secrets
   printf '%s' '<supabase-password>' > deploy/secrets/supabase_db_password
   printf '%s' '<gmail-app-password>' > deploy/secrets/mail_password
   chmod 0600 deploy/secrets/supabase_db_password deploy/secrets/mail_password
   ```

   Keep these files private. `deploy/secrets/` and `deploy/.env.local` are git-ignored.

3. Build and start the stack from the repository root:

   ```sh
   docker compose --env-file deploy/.env.local \
     -f deploy/compose.yaml \
     -f deploy/compose.local.yaml \
     up --build -d
   ```

4. Open `http://localhost:3000` (or the configured `NGINX_HOST_PORT`). The frontend is served by Nginx and routes `/api/` requests to the backend container.

5. Inspect and stop the stack:

   ```sh
   docker compose --env-file deploy/.env.local \
     -f deploy/compose.yaml -f deploy/compose.local.yaml ps
   docker compose --env-file deploy/.env.local \
     -f deploy/compose.yaml -f deploy/compose.local.yaml logs -f
   docker compose --env-file deploy/.env.local \
     -f deploy/compose.yaml -f deploy/compose.local.yaml down
   ```

Dockerized local testing uses the repository Dockerfiles and does not deploy to the VPS. For the full credential, Supabase, Dockerfile, and Ansible details, see [Containerized Deployment: Test locally with Docker Compose](ContainerizedDeployment.md#test-locally-with-docker-compose).

## CI and deployment

GitHub Actions runs backend verification and Flutter analysis/tests on pushes and pull requests. CI uses Java 21, PostgreSQL 17, and Flutter 3.47.7 stable. After all required CI workflows succeed, `Container Deploy` builds and publishes commit-SHA-tagged images and uses Ansible to deploy `dev` to test and `master` to production.

The old JAR upload/systemd and static-file rsync deployment steps have been replaced by Docker Compose and Ansible. Apache remains installed on the VPS and retains ports 80/443, certificates, and `ProxyPass` routing. See [Containerized Deployment](ContainerizedDeployment.md) for the Dockerfiles, Compose configuration, Ansible inventory/playbooks, GitHub secrets, Supabase setup, database migration guidance, and first-deployment checklist.

## Run CI checks locally

```sh
(cd backend && ./mvnw --batch-mode verify)
(cd frontend && flutter pub get && flutter analyze --no-fatal-infos && flutter test --coverage)
```

## Deployment design

Docker Compose makes the frontend and backend runtime reproducible. Supabase hosts PostgreSQL outside the VPS. Apache remains the public edge proxy so the existing port 80/443 ownership, TLS certificates, and HTTPS behavior can be retained.
