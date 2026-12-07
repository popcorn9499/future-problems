# Backend Documentation

## Installation

### Interactive API reference

Use the [GoBison API documentation](https://www.postman.com/moreaboutrebekah-4859954/gobison/http-request/5wjr6s8/create-ride-offer) in Postman to send requests and inspect example responses. All endpoints listed in the Postman collection are implemented in this project.

### Requirements

- Java 21+
- PostgreSQL with Postgis extension
- Maven Wrapper (included in `backend/mvnw`)
- Flyway for database schema migrations
- A Gmail account with an app password for SMTP, or an SMTP-compatible test configuration

### Local setup

For a quick local testing setup, follow
[Test locally with Docker Compose](ContainerizedDeployment.md#test-locally-with-docker-compose).

1. Create `backend/local.properties` from `backend/local.properties.example`.
2. Set `SUPABASE_DB_URL`, `SUPABASE_DB_USERNAME`, `SUPABASE_DB_PASSWORD`, and `MAIL_PASSWORD`.
3. Start the backend:

   ```bash
   cd backend
   ./mvnw spring-boot:run
   ```

The backend listens on port `8080` by default. Configure Flyway migrations, JPA, SMTP, sessions, and CORS in `backend/src/main/resources/application.properties`.

### Local properties

| Property | Purpose |
| --- | --- |
| `SUPABASE_DB_URL` | PostgreSQL JDBC URL |
| `SUPABASE_DB_USERNAME` | PostgreSQL user |
| `SUPABASE_DB_PASSWORD` | PostgreSQL password |
| `MAIL_PASSWORD` | SMTP account/app password |

The database configuration is validated by Flyway and Hibernate. JPA uses `ddl-auto=validate`; database schema changes belong in Flyway migrations under `backend/src/main/resources/db/migration/`, where each versioned migration is named `V<version>__<description>.sql`.

### Changing the database schema

1. Choose the next unused migration version and create a SQL file in `backend/src/main/resources/db/migration/`. For example, use `V3__add_profile_badges.sql` after `V2__create_ride_join_requests.sql`.
2. Put only PostgreSQL forward-migration SQL in the file. Update or add tables, columns, indexes, constraints, and other schema objects as needed. Do not edit a migration that has already been applied.
3. Update the corresponding JPA entities and keep `spring.jpa.hibernate.ddl-auto=validate` in `application.properties`. Hibernate validates the entities against the migrated schema when the application starts.
4. Start the backend with the configured database credentials. Flyway applies pending migrations automatically before JPA validation.

Example migration:

```sql
ALTER TABLE users
    ADD COLUMN profile_badge varchar(50);

CREATE INDEX idx_users_profile_badge
    ON users(profile_badge);
```

Test each migration against a PostgreSQL/PostGIS database with the JPA entities. For an existing database, verify the migration and resulting application startup in a test environment before production; `baseline-on-migrate=true` allows Flyway to baseline a non-empty database that has no migration history, so existing schema state must still be checked before relying on a new migration.

## Testing

Run backend tests from `backend/`:

```bash
./mvnw clean test
```

The suite covers:

- Authentication
- Profiles
- Ride creation, retrieval, updates, and cancellation
- Join requests
- Dashboard agreements
- Live chat
- Reporting
- Persistence mappings
- Geocoding
- Security
