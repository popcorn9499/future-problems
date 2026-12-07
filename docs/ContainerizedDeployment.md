# Containerized Deployment

This guide covers the Dockerfiles and Ansible deployment configuration under `deploy/`. Apache remains the public TLS endpoint; Supabase hosts PostgreSQL. The local Compose setup is for testing the containers without changing the existing VPS deployment.

## Architecture

```text
Browser -- HTTPS :443 --> Apache on the VPS
                              `-- all paths --> 127.0.0.1:8083 (production) or :8082 (test)
                                                   |
                                                   v
                                                Nginx :80
                                                  |-- /api/* --> backend:8080
                                                  `-- /*      --> Flutter web assets

Backend -- TLS --> Supabase PostgreSQL session pooler
```

Apache owns ports 80/443, certificates, the HTTP-to-HTTPS redirect, and one reverse-proxy target per vhost. Nginx serves the Flutter app and proxies API requests over the private Compose network. Only Nginx is published on a loopback host port; the backend has no host port.

## Deployment files

- `deploy/backend.Dockerfile` packages the Spring Boot application as a non-root Java 21 container.
- `deploy/frontend.Dockerfile` builds Flutter web with `API_BASE_URL`, then copies the output into Nginx.
- `deploy/nginx-frontend.conf` serves static files, supports Flutter client-side routes, and proxies `/api/` to the backend.
- `deploy/compose.yaml` defines backend, frontend, private networking, and read-only credential mounts.
- `deploy/compose.local.yaml` builds both images from the local repository and adds a local PostGIS database for development.
- `deploy/compose.db.yaml` starts only a local PostGIS database for developers running the backend and frontend on the host.
- `deploy/ansible/site.yml` validates inputs, deploys the selected images, manages Apache, and attempts rollback if cutover fails.
- `deploy/ansible/group_vars/` contains non-secret shared and environment-specific settings. `deploy/ansible/examples/` has Vault variable templates.
- `.github/workflows/container-deploy.yml` runs on pushes to `dev` and `master`, waits for all required CI workflows on the same commit, then publishes commit-tagged images to GHCR and Docker Hub. This keeps branch-specific deployment badges accurate.

Published images:

- Backend: [Docker Hub](https://hub.docker.com/r/popcorn9499/gobison-backend)
- Frontend: [Docker Hub](https://hub.docker.com/r/popcorn9499/gobison-frontend)

Docker build context is the repository root, even though the Dockerfiles live in `deploy/`; `COPY` paths are relative to that context. `COPY --from=build` copies generated artifacts between Docker build stages.

## Local development with only a database container

To run the application directly on your machine while using Docker only for PostgreSQL/PostGIS:

1. Copy the sample environment file and create a local database password:

   ```sh
   cp deploy/.env.local.example deploy/.env.local
   mkdir -p deploy/secrets
   printf '%s' 'choose-a-local-password' > deploy/secrets/supabase_db_password
   chmod 600 deploy/secrets/supabase_db_password
   ```

   Use your own local password in place of `choose-a-local-password`; do not reuse production credentials.
2. Start the database container:

   ```sh
   docker compose --env-file deploy/.env.local \
     -f deploy/compose.db.yaml up -d
   ```

   PostgreSQL is available only on `127.0.0.1:5432` by default. Change `POSTGRES_HOST_PORT` in `deploy/.env.local` if that port is already in use.
3. Configure the backend's ignored `backend/local.properties` using `backend/local.properties.example`, with:

   ```properties
   SUPABASE_DB_URL=jdbc:postgresql://localhost:5432/gobison
   SUPABASE_DB_USERNAME=postgres
   SUPABASE_DB_PASSWORD=choose-a-local-password
   ```

   Use the same password written to `deploy/secrets/supabase_db_password`. Start the backend with `cd backend && ./mvnw spring-boot:run`; Flyway creates the schema on its first startup.
4. Stop the database when finished:

   ```sh
   docker compose --env-file deploy/.env.local \
     -f deploy/compose.db.yaml down
   ```

   The `postgres-dev-data` volume preserves the database. Append `-v` to `down` only when you want to delete that local data.

## Test locally with Docker Compose

The local Compose override starts a PostGIS-enabled PostgreSQL container alongside the backend and frontend. Its data is kept in the `postgres-data` volume. Flyway creates the schema on the first startup, and Hibernate validates it (`ddl-auto=validate`) afterwards.

1. Copy the sample configuration and edit it:

   ```sh
   cp deploy/.env.local.example deploy/.env.local
   ```

   The example values connect to the local Compose database (`db:5432/gobison`); keep them for local use. Do not use production/Supabase credentials for this local stack.
2. Create `deploy/secrets/supabase_db_password` and `deploy/secrets/mail_password`. These are mounted read-only into the backend. On Fedora, Compose applies a private SELinux label (`:Z`). Ensure the files are readable by the container's UID/GID `10001`:

   ```sh
   sudo chown root:10001 deploy/secrets/supabase_db_password deploy/secrets/mail_password
   sudo chmod 0440 deploy/secrets/supabase_db_password deploy/secrets/mail_password
   ```

   Set `supabase_db_password` to a password for the local PostgreSQL container; it is shared with the database service through the mounted secret. Use a Gmail App Password for mail. Keep these files private; `.gitignore` excludes `deploy/secrets/` and `deploy/.env.local`.
3. From the repository root, build and start both containers:

   ```sh
   sudo docker compose --env-file deploy/.env.local \
     -f deploy/compose.yaml \
     -f deploy/compose.local.yaml \
     up --build -d
   ```

   Open `http://localhost:3000` (or the configured `NGINX_HOST_PORT`). Nginx serves the frontend and routes `/api/` to the backend inside Docker.
4. Inspect the services and logs:

   ```sh
   sudo docker compose --env-file deploy/.env.local \
     -f deploy/compose.yaml -f deploy/compose.local.yaml ps
   sudo docker compose --env-file deploy/.env.local \
     -f deploy/compose.yaml -f deploy/compose.local.yaml logs -f
   ```

5. Stop the local stack when finished:

   ```sh
   sudo docker compose --env-file deploy/.env.local \
     -f deploy/compose.yaml -f deploy/compose.local.yaml down
   ```

   This keeps the `postgres-data` volume. To also remove the local database data, append `-v` to the `down` command.

For direct Docker builds instead of Compose, run these from the repository root:

```sh
sudo docker build -f deploy/backend.Dockerfile -t gobison-backend:local .
sudo docker build -f deploy/frontend.Dockerfile \
  --build-arg API_BASE_URL=http://localhost:3000 \
  -t gobison-frontend:local .
```

## Supabase and environment configuration

Use the Supabase **Session pooler** connection details, including the displayed host, port, database, and username. The JDBC URL should use `sslmode=require`; keep its password in the Vault file for Ansible deployments or `deploy/secrets/supabase_db_password` for local Compose. Check Supabase network restrictions and confirm the VPS can make outbound TLS connections.

Keep test and production data isolated; separate Supabase projects are preferred. If migrating an existing database, take and verify backups, migrate the data, and verify it in Supabase before switching application traffic. Flyway applies versioned schema migrations when the backend starts; the playbook does not migrate database data.

Environment defaults are in:

| Environment | Compose project | Stack directory on VPS | Nginx host port | Supabase JDBC URL |
| --- | --- | --- | ---: | --- |
| Production | `gobison-production` | `/DockerContainers/gobison/production` | `8083` | `deploy/ansible/group_vars/production/vars.yml` |
| Test | `gobison-test` | `/DockerContainers/gobison/test` | `8082` | `deploy/ansible/group_vars/test/vars.yml` |

Replace the placeholder pooler host before deployment. Check that the Apache certificate paths exist and that the managed vhost names do not conflict with existing configuration.

## Ansible and Vault setup

The inventory targets `popicraft.net` as `deploybot` over SSH port `2525`. Docker Engine and the Docker Compose v2 plugin must already be installed; Ansible does not install or replace Docker Engine.

The current playbook uses `become: true` for tasks that write root-owned files, manage Apache, and control Docker. A straightforward sudoers rule that supports those Ansible tasks is:

```sudoers
# /etc/sudoers.d/ansible-deploybot
deploybot ALL=(root) NOPASSWD: ALL
```

On Ubuntu, create or edit the file with `sudo visudo -f /etc/sudoers.d/ansible-deploybot`, then validate it with `sudo visudo -cf /etc/sudoers.d/ansible-deploybot` and inspect the effective permissions with `sudo -l -U deploybot`. `NOPASSWD: ALL` grants `deploybot` unrestricted root-level command execution through sudo; it is convenient for automation but is not least privilege. For a tighter policy, redesign the playbook to use narrowly scoped root-owned helper scripts and allow only those scripts in sudoers.

1. From `deploy/ansible`, install the collection and check playbook syntax:

   ```sh
   ansible-galaxy collection install -r requirements.yml
   ansible-playbook -i inventory.ini site.yml --syntax-check
   ```

2. Set each environment's real Supabase JDBC URL and confirm the Apache TLS paths in `group_vars/`.
3. Copy the appropriate example Vault files, replace placeholders, and encrypt them. Ansible prompts for a Vault password; use the same password for both environment files and store it in a password manager:

   ```sh
   cp examples/production-vault.yml /tmp/gobison-production-vault.yml
   cp examples/test-vault.yml /tmp/gobison-test-vault.yml
   # Edit both temporary files with the real credentials.
   ansible-vault encrypt /tmp/gobison-production-vault.yml \
     --output group_vars/production/vault.yml
   ansible-vault encrypt /tmp/gobison-test-vault.yml \
     --output group_vars/test/vault.yml
   ```

   Vault files contain the Supabase username/password, mail password, and read-only GHCR credentials. Never commit unencrypted secrets. The repository ignores `vault.yml`; verify encrypted files begin with `$ANSIBLE_VAULT;` before force-adding them for CI.
4. Create Docker Hub repositories named `gobison-backend` and `gobison-frontend` under the publishing account. Add repository Actions secrets `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN`, using a Docker Hub access token with permission to push to both repositories. The workflow publishes commit-SHA-tagged images to Docker Hub and GHCR; production deployment continues to pull from GHCR.
5. Configure GitHub Actions secrets `DEPLOY_SSH_KEY`, `DEPLOY_KNOWN_HOSTS`, and `ANSIBLE_VAULT_PASSWORD`. The deployment workflow uses GitHub Environments named `test` and `production`; add secrets there or as repository secrets, and consider required reviewers for production.

Ansible writes the Compose files, environment, and protected password files under each environment's stack directory in `/DockerContainers/gobison/`, pulls exact application images, starts the stack, and smoke-tests the Flutter HTML shell, bootstrap script, and compiled JavaScript bundle. It also checks the Apache HTTP-to-HTTPS redirect, certificate, and HTTPS frontend/API routes before completing cutover. The standalone health-check play is tagged `Test` and runs from the Ansible control machine. It validates the redirect target, certificate, Flutter app assets, backend auth route, and database access via a login request with an invalid `.example` account (expected `401`; no data is changed).

To run only the standalone checks, from `deploy/ansible`, select the environment with `--limit`. These commands run checks only; they do not deploy images or change the stack:

```sh
# Test environment
ansible-playbook -i inventory.ini site.yml \
  --limit test --tags Test \
  --private-key ~/.ssh/deployKey --ask-vault-pass

# Production environment
ansible-playbook -i inventory.ini site.yml \
  --limit production --tags Test \
  --private-key ~/.ssh/deployKey --ask-vault-pass
```

The test and production checks target separate domains and stacks, as configured in `group_vars/test/` and `group_vars/production/`. The invalid `.example` login probe should return `401` without changing data in either environment. Package installation, image-pull, stack cutover, and standalone health-check failures trigger an email to the recipients listed in `deployment_notification_recipients` in `group_vars/all.yml` (currently `logan@popicraft.net`), sent from `gobison.uofm@gmail.com` using its encrypted `mail_password` Gmail App Password. Add more email addresses to that YAML list to notify additional recipients. The Ansible control machine must be able to connect to `smtp.gmail.com:587`; install the `community.general` collection with `ansible-galaxy collection install -r requirements.yml`. The playbook and inventory stay on the Ansible control machine; only the configured stack files and runtime data are placed on the VPS.

## GitHub Actions status

`container-deploy.yml` builds and pushes SHA-tagged backend and frontend images only after the required CI workflows succeed. At present, its `master` trigger is commented out and its Ansible install/configure/deploy steps are commented out, so it does not deploy containers automatically.
