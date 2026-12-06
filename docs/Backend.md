# Backend Documentation

## Installation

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

## Authentication and sessions

The API uses an HTTP-only `JSESSIONID` cookie, not bearer tokens. Sessions last 24 hours and use cookie tracking. CSRF is disabled in the current implementation.

The frontend sends credentials with same-origin or configured cross-origin cookie support. Local browser origins allowed by default are `http://localhost:3000` and `http://127.0.0.1:3000`. Production origins are configured in `gobison.auth.allowed-origins`.

All authenticated endpoints require the session principal to resolve to a non-deleted user unless the endpoint documentation says otherwise.

### Common HTTP status values

| Status | Meaning |
| --- | --- |
| `400` | Invalid JSON or request values |
| `401` | No valid session or the referenced authenticated user does not exist |
| `403` | Authenticated but not permitted to perform the operation |
| `404` | Requested resource or participant does not exist |
| `409` | State conflict, such as a duplicate resource or posting already changed |
| `422` | Valid request syntax, but an invalid address or incorrect verification code |
| `500` | Server or persistence failure |
| `503` | Temporary geocoding service failure |

## API overview

Base path: `/api/v1`

Request and response bodies are JSON unless stated otherwise. UUID fields use UUID string values. ISO timestamps are serialized as ISO 8601 UTC values. Times use 24-hour `HH:mm` strings. Days use Java `DayOfWeek` names: `MONDAY` through `SUNDAY`.

### Interactive API reference

Use the [GoBison API documentation](https://www.postman.com/moreaboutrebekah-4859954/gobison/http-request/5wjr6s8/create-ride-offer) in Postman to send requests and inspect example responses.

## Authentication endpoints

| Method | Path | Authentication | Request | Successful response |
| --- | --- | --- | --- | --- |
| POST | `/api/v1/auth/register` | Public | `RegisterAccountRequest` | `201` with `RegisterAccountResponse` |
| POST | `/api/v1/auth/login` | Public | `{ "email": "...", "password": "..." }` | `200` with current user |
| POST | `/api/v1/auth/verify-email` | Session | `{ "code": "123456" }` | `200` with `{ "universityVerified": true }` |
| GET | `/api/v1/auth/me` | Session | None | `200` with current user |
| POST | `/api/v1/auth/logout` | Session | None | `204`; session invalidated |

### Register account

```json
{
  "firstName": "Logan",
  "lastName": "Smith",
  "email": "logan@example.edu",
  "password": "password"
}
```

`firstName` and `email` are required and non-blank; `email` must be valid. `lastName` may be empty in the model's current validation. The password is non-blank and is stored using BCrypt. Response:

```json
{
  "id": "logan@example.edu",
  "firstName": "Logan",
  "lastName": "Smith",
  "email": "logan@example.edu",
  "createdAt": "2026-12-05T22:45:20Z"
}
```

Registration also creates a session and sends a six-digit verification email. `409` is returned for an email that is already registered or an already deleted account.

### Login

The email is trimmed and lowercased before lookup. Login establishes a session and returns:

```json
{
  "user": {
    "userId": "logan@example.edu",
    "firstName": "Logan",
    "lastName": "Smith",
    "email": "logan@example.edu",
    "verified": true,
    "isDeleted": false
  }
}
```

An unverified user receives a new verification code while logging in. `401` indicates unknown credentials or a password mismatch. `403` with `ACCOUNT_DELETED` is returned for a deleted account.

### Email verification

The code must contain exactly six digits. `400` means malformed, `422` means incorrect, `409` means already verified, and `401` means no authenticated session.

## User endpoints

| Method | Path | Request | Successful response |
| --- | --- | --- | --- |
| GET | `/api/v1/users/me/profile` | None | Current user's profile |
| PATCH | `/api/v1/users/me/profile` | One or more profile fields | Updated current user's profile |
| GET | `/api/v1/users/{userId}/profile` | `userId` is the user's email | Public profile |
| DELETE | `/api/v1/users/me` | None | `204`; account and session deleted |
| GET | `/api/v1/users/{userId}/reviews` | User email path parameter | Review summary |
| POST | `/api/v1/users/{userId}/reviews` | `{ "rating": 5, "comment": "..." }` | Updated review summary |

### Profile fields

Profile responses contain:

```json
{
  "email": "logan@example.edu",
  "firstName": "Logan",
  "lastName": "Smith",
  "age": 25,
  "gender": "she/her",
  "description": "Bison rider",
  "avatarColor": "#8F00FF",
  "dateOfBirth": "2001-05-12"
}
```

The public profile omits `dateOfBirth`. The backend currently stores pronouns in `pronouns` but serializes the value as `gender`.
For Logan Smith's example profile, the pronouns are `she/her`.

`PATCH` updates only supplied fields:

- `firstName`, `lastName`, `pronouns`, `description`, and `avatarColor` must not be blank when supplied.
- `dateOfBirth` uses `YYYY-MM-DD`; send `null` to clear it.
- The date of birth must describe a person at least 15 years old.
- `age` is legacy data. It may be supplied as an integer, but explicitly sending `null` is invalid.
- Omitted fields remain unchanged.

Example:

```json
{
  "firstName": "Logan",
  "dateOfBirth": "2000-01-12",
  "pronouns": "she/her",
  "avatarColor": "#8F00FF"
}
```

Age is recalculated from date of birth when available. `400` indicates a blank string, underage date, or explicit null legacy age. `401` indicates an invalid current session. Public profile lookup is `404` for unknown or deleted users.

### Account deletion

`DELETE /api/v1/users/me` invalidates the server session, clears the security context, expires `JSESSIONID`, and returns `204`.

### User reviews

Rating must be 1 through 5; comment may contain at most 1000 characters and may be omitted. Response fields:

```json
{
  "averageRating": 4.5,
  "reviewCount": 2,
  "canReview": true,
  "hasReviewed": false,
  "currentUserRating": null,
  "currentUserComment": null,
  "reviews": []
}
```

`reviews` is an anonymized list and includes no reviewer identity.

## Ride endpoints

Ride creation and management require a verified user.

### Shared ride request fields

| Field | Type | Rules |
| --- | --- | --- |
| `rideType` | enum | `arriving`, `departing`, or `roundTrip` |
| `city` | string | Required, maximum 255 characters |
| `streetAddress` | string | Optional text label; maximum 255 characters |
| `location` | object | Optional `{ "latitude": number, "longitude": number }` |
| `arrivalTime` | string | `HH:mm`; required for arriving and round-trip rides |
| `departureTime` | string | `HH:mm`; required for departing and round-trip rides |
| `departureTime` | string | For round trips, must be later than `arrivalTime` |
| `daysOfWeek` | array | Non-empty list of weekdays |
| `description` | string | Optional; blank values are cleared |

Creation allows Monday through Sunday. Provide either `streetAddress` or `location`; otherwise validation fails. If location is omitted and address text is present, the backend geocodes the address.

For listing responses, pickup locations are generalized to a 500-meter privacy area. Detail and update responses return the exact saved location.

### Create and list ride requests

| Method | Path | Query parameters | Successful response |
| --- | --- | --- | --- |
| POST | `/api/v1/rides/requests` | None | `201` with created request/legs |
| GET | `/api/v1/rides/requests` | `city`, `daysOfWeek`, `rideType`, `departureTime`, `arrivalTime` | `200` with `{ "requests": [...] }` |

Create example:

```json
{
  "rideType": "roundTrip",
  "city": "Winnipeg",
  "streetAddress": "123 Campus Road",
  "arrivalTime": "09:00",
  "departureTime": "17:00",
  "daysOfWeek": ["MONDAY", "WEDNESDAY", "FRIDAY"],
  "description": "Library stop",
  "location": {
    "latitude": 49.808,
    "longitude": -97.137
  }
}
```

Round-trip creation creates two linked legs. The response uses `rideType: "roundTrip"`, shared `roundTripId`, `arrivalId`, and `departureId`, instead of a single `requestId`.

### Create and list ride offers

| Method | Path | Query parameters | Successful response |
| --- | --- | --- | --- |
| POST | `/api/v1/rides/offers` | None | `201` with created offer/legs |
| GET | `/api/v1/rides/offers` | `city`, `daysOfWeek`, `rideType`, `departureTime`, `arrivalTime` | `200` with `{ "offers": [...] }` |

Offer creation uses the same ride fields plus:

| Field | Type | Rules |
| --- | --- | --- |
| `passengerNum` | integer | Required; 1 through 9 |
| `askingForDrivers` | boolean | Optional; defaults to false |

Example:

```json
{
  "rideType": "departing",
  "city": "Winnipeg",
  "streetAddress": "123 Campus Road",
  "departureTime": "17:00",
  "daysOfWeek": ["MONDAY", "WEDNESDAY"],
  "passengerNum": 3,
  "askingForDrivers": false,
  "description": "Room for bags"
}
```

### Ride list filters

The optional filters are:

- `city`
- `daysOfWeek`
- `rideType`
- `departureTime`
- `arrivalTime`

Each list response includes one entry per one-way leg or round trip. Listing entries contain:

```json
{
  "rideType": "roundTrip",
  "departureTime": "17:00",
  "roundTripId": "uuid",
  "requestId": null,
  "arrivalId": "uuid",
  "departureId": "uuid",
  "userId": "owner@example.edu",
  "city": "Winnipeg",
  "arrivalTime": "09:00",
  "daysOfWeek": ["MONDAY", "WEDNESDAY", "FRIDAY"],
  "description": "Library stop",
  "status": "OPEN",
  "location": {
    "longitude": -97.14,
    "latitude": 49.81
  },
  "poster": {
    "userId": "owner@example.edu",
    "firstName": "Arthur",
    "lastName": "Dent",
    "avatarColor": "#..."
  },
  "joinRequestStatus": null
}
```

Offer listings additionally contain `passengerNum` and `askingForDrivers`; `streetAddress` is omitted from listing privacy responses.

### Manage one leg or round trip

Use the UUID of a single leg for `{id}`.

| Method | Path | Request | Successful response |
| --- | --- | --- | --- |
| GET | `/api/v1/rides/requests/{id}` | None | Request detail |
| PATCH | `/api/v1/rides/requests/{id}` | Full one-way request edit | Updated request detail |
| PATCH | `/api/v1/rides/requests/{id}/round-trip` | Full round-trip request edit | Arrival and departure leg details |
| DELETE | `/api/v1/rides/requests/{id}` | Optional `confirmParticipants=true` | `204` |
| GET | `/api/v1/rides/offers/{id}` | None | Offer detail |
| PATCH | `/api/v1/rides/offers/{id}` | Full offer edit | Updated offer/round trip |
| DELETE | `/api/v1/rides/offers/{id}` | Optional `confirmParticipants=true` | `204` |

PATCH rides send the full edit form, not a partial patch:

```json
{
  "city": "Winnipeg",
  "streetAddress": "123 Campus Road",
  "arrivalTime": "09:00",
  "departureTime": "17:00",
  "daysOfWeek": ["MONDAY", "WEDNESDAY", "FRIDAY"],
  "description": null,
  "passengerNum": 3,
  "askingForDrivers": true,
  "location": null
}
```

`passengerNum` and `askingForDrivers` are offer-only fields. `null` can clear `description`. A round-trip edit requires both arrival and departure times; departure must be later than arrival. Each leg keeps at least one weekday.

`409` is returned when the ride is cancelled or already changed, or another participant exists. DELETE with existing participants initially returns:

```json
{
  "code": "CONFIRMATION_REQUIRED"
}
```

Repeat with `?confirmParticipants=true` to cancel all legs and preserve ride/membership records. Ride status is set to `CANCELLED`.

Other ride errors:

- `422` with `{"code":"INVALID_ADDRESS", "message":"..."}` for an invalid address.
- `503` with `{"code":"GEOCODING_UNAVAILABLE", "message":"..."}` for temporary geocoding failure.
- `500` with `{"message":"Unable to create ride"}` for persistence failure during creation.
- `403` for an unverified or non-owner user where applicable.

## Join request endpoints

| Method | Path | Request | Successful response |
| --- | --- | --- | --- |
| POST | `/api/v1/rides/offers/{offerId}/join-offers` | None | `201` join request |
| POST | `/api/v1/rides/requests/{requestId}/join-requests` | None | `201` join request |
| GET | `/api/v1/rides/join-requests/pending` | None | Pending requests for owned postings |
| POST | `/api/v1/rides/join-requests/{joinId}/accept` | None | Accepted join request |
| POST | `/api/v1/rides/join-requests/{joinId}/reject` | None | Rejected join request |
| DELETE | `/api/v1/rides/offers/{offerId}/join-offers` | None | `204`; applicant cancels |
| DELETE | `/api/v1/rides/requests/{requestId}/join-requests` | None | `204`; applicant cancels |

Join response:

```json
{
  "joinId": 12,
  "offerId": "uuid",
  "requestId": null,
  "userEmail": "applicant@example.edu",
  "firstName": "Ari",
  "lastName": "User",
  "role": "PASSENGER",
  "status": "PENDING",
  "createdAt": "2026-12-05T22:45:20Z"
}
```

Possible join error codes include `POSTING_NOT_FOUND`, `JOIN_REQUEST_NOT_FOUND`, `OWN_POSTING`, `NOT_POSTING_OWNER`, `ALREADY_JOINED`, `ALREADY_REQUESTED`, `POSTING_CLOSED`, `POSTING_FULL`, and `JOIN_REQUEST_NOT_PENDING`.

## Dashboard endpoints

| Method | Path | Successful response |
| --- | --- | --- |
| GET | `/api/v1/dashboard/agreements` | Agreements containing the current user |
| DELETE | `/api/v1/dashboard/agreements/{agreementId}/membership` | `204`; leave the agreement |

Dashboard agreement fields include:

- shared agreement `id`
- individual `listingId`
- optional shared `roundTripId`
- `rideType`, `listingType`, origin/destination
- arrival/departure times
- weekdays
- status
- `createdByCurrentUser`
- `drivers` and `passengers`

## Live chat endpoints

All live chat endpoints require an authenticated session. Participant IDs are user email addresses.

| Method | Path | Request | Successful response |
| --- | --- | --- | --- |
| POST | `/api/v1/conversation` | `{ "participantId": "other@example.edu" }` | `201` conversation |
| GET | `/api/v1/conversations` | None | `{ "conversations": [...] }` |
| GET | `/api/v1/conversations/{conversationId}/messages` | `limit` and optional `before` query parameters | Message page |
| POST | `/api/v1/conversations/{conversationId}/messages` | `{ "content": "Hello" }` | `201` message |
| PATCH | `/api/v1/conversations/{conversationId}/read` | None | Read receipt summary |

Create a conversation:

```json
{
  "conversationId": "uuid",
  "participants": ["logan@example.edu", "arthur@example.edu"],
  "createdAt": "2026-12-05T22:45:20Z"
}
```

`participantId` must be a valid, non-empty email and cannot be the current user's email. Creating the same conversation twice returns `409`.

Conversation summaries include the other participant, last message, last-message timestamp, and unread count. Message retrieval defaults to 50 messages:

```text
GET /api/v1/conversations/{conversationId}/messages?limit=50&before={messageId}
```

`limit` must be at least 1. `before` is a message ID and returns older messages. The pagination object contains `limit`, `hasMore`, and `nextCursor`.

Each message contains `messageId`, `senderId`, `content`, `sentAt`, and `readAt`. Sending requires non-blank content and returns `201`.

Mark-read updates incoming unread messages only. It returns:

```json
{
  "conversationId": "uuid",
  "markedAsRead": 3,
  "messageIds": ["uuid"],
  "readAt": "2026-12-05T22:45:20Z"
}
```

Mapped chat errors use an empty response body:

| Status | Meaning |
| --- | --- |
| `400` | Invalid participant email, blank content, or invalid limit |
| `401` | Authenticated user is missing |
| `403` | User is not a conversation participant |
| `404` | Conversation, participant, or message cursor not found |
| `409` | Conversation already exists |
| `500` | Persistence or transaction failure |

## Reporting endpoints

| Method | Path | Request | Successful response |
| --- | --- | --- | --- |
| GET | `/api/v1/conversations/{conversationId}/report-rides` | None | Shared rides for reporting |
| POST | `/api/v1/conversations/{conversationId}/reports` | `{ "category", "description", "agreementId", "requestId" }` | `201` |
| GET | `/api/v1/dashboard/agreements/{agreementId}/report-dates` | `listingId`; optional `passengerEmail` or `driverEmail` | Valid ride date range |
| POST | `/api/v1/dashboard/agreements/{agreementId}/reports` | Ride-report fields | `201` |

Conversation report submission:

```json
{
  "category": "SAFETY",
  "description": "Details",
  "agreementId": 12,
  "requestId": "uuid"
}
```

Shared rides returned for conversation reporting contain `agreementId` and a display `label`.

Dashboard report-date query example:

```text
/api/v1/dashboard/agreements/12/report-dates
  ?listingId={uuid}
  &passengerEmail=person@example.edu
```

Specify exactly one of `passengerEmail` or `driverEmail`. The response contains `firstDate`, `lastDate`, and matching `weekdays`.

Ride report submission fields:

```json
{
  "passengerEmail": "person@example.edu",
  "driverEmail": null,
  "listingId": "uuid",
  "rideDate": "2026-12-07",
  "category": "SAFETY",
  "description": "Details",
  "requestId": "uuid",
  "incidentConfirmed": true
}
```

Exactly one participant email must be supplied. If `incidentConfirmed` is true, the report is submitted as an incident-confirmed report. The `description` is trimmed and defaults to an empty string.

## Testing

Run backend tests from `backend/`:

```bash
./mvnw clean test
```

The suite covers authentication, profiles, ride creation/retrieval/updates/cancellation, join requests, dashboard agreements, live chat, reporting, persistence mappings, geocoding, and security.
