# Deployment

GoBison is hosted at [gobison.popicraft.net](https://gobison.popicraft.net) on a Hetzner VPS.

Test site hosted at [test.gobison.popicraft.net](https://test.gobison.popicraft.net) now now live

## Target server environment

The table describes the intended state after the container cutover; verify the current VPS configuration before applying it.

| Component | Version / purpose |
| --- | --- |
| Ubuntu | 24.04 |
| Docker Compose | Runs the Flutter web frontend, Spring Boot backend, and PostGIS database |
| PostgreSQL/PostGIS | Application database; persistent data is stored in a host directory under `/DockerContainers` |
| Apache | Retains ports 80/443, TLS certificates, and reverse proxy routing to loopback-only containers |

## Local development

Install Java 21, Flutter 3.47.7 (stable), and PostgreSQL. The database schema must already exist; Hibernate validates it rather than creating it.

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

## CI and deployment

GitHub Actions runs backend verification and Flutter analysis/tests on pushes and pull requests. CI uses Java 21, PostgreSQL 17, and Flutter 3.47.7 stable. After all required CI workflows succeed, `Container Deploy` builds and publishes commit-SHA-tagged images and uses Ansible to deploy `dev` to test and `master` to production.

The old JAR upload/systemd and static-file rsync deployment steps have been replaced by Docker Compose and Ansible. Apache remains installed on the VPS and retains ports 80/443, certificates, and `ProxyPass` routing. See [Containerized Deployment](ContainerizedDeployment.md) for the actual Dockerfiles, Compose configuration, Ansible inventory/playbooks, GitHub secrets, database migration safeguards, and first-deployment checklist.

## Run CI checks locally

```sh
(cd backend && ./mvnw --batch-mode verify)
(cd frontend && flutter pub get && flutter analyze --no-fatal-infos && flutter test --coverage)
```

## Deployment design

Docker Compose makes the frontend and backend runtime reproducible alongside PostgreSQL. Apache remains the public edge proxy so the existing port 80/443 ownership, TLS certificates, and HTTPS behavior can be retained.
