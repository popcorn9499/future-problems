# Testing

This is a summary of how we test GoBison. The backend has about 456 tests in 59 files, the frontend has about 707 tests in 41 files plus 30 integration tests in 5 files. They all run automatically in GitHub Actions on every push and pull request.

## Approach

We test in layers. Most tests are fast and don't need a database or a browser, and a smaller number run against real infrastructure. When a test fails, the layer it belongs to should tell you roughly where the bug is.

| Layer | What it covers | Where |
| --- | --- | --- |
| Unit | Domain models, entity mapping, services, repositories, validators, controllers (Flutter) | Backend and frontend |
| Controller | One Spring controller with the real security rules, services mocked | Backend |
| Integration (backend) | Real service and repository code against PostgreSQL | Backend |
| Widget | Flutter pages rendered with fake services | Frontend |
| Browser integration | The real app in Chrome against a mock backend: registration, email verification and the ride forms | Frontend |

## Backend

Tools: JUnit, Mockito, Spring Boot test support (`@WebMvcTest`, `@SpringBootTest`), `spring-security-test`, and AssertJ in one file. Test packages mirror the production code (`auth`, `dashboard`, `joinrides`, `livechat`, `reporting`, `rides`, `user`).

### Unit tests

Domain and entity tests are plain JUnit. They check constructors, getters and setters, and that entities map to domain objects and back without losing fields (`UserTest`, `MessageTest`, `RideEntityMappingTest`, `JoinRequestEntityTest`).

Services and repository classes are tested with Mockito. Most of the effort goes into edge cases and failure paths:

- **Auth and accounts:** registration normalises the email and hashes the password, rejects duplicates, and blocks a deleted account's email from being reused. Profile updates only change the fields that were sent and reject blank values. `SessionAuthenticationServiceTest` checks that only the authenticated username is stored in the session and no credentials.
- **Messaging:** conversations can't be created with yourself or with a missing user. Message pages use a cursor and a limit, with separate errors for a missing conversation and a non-participant, and the fetch limit doesn't overflow at the integer maximum. Marking messages read returns the updated ids.
- **Rides:** owners can read and edit their own request or offer, but not after someone else has joined. Round trips update both legs and keep their ids. An edit is dropped if the address lookup is cancelled or a participant joins between checks.
- **Join requests:** the submit, review, and cancel services each have their own test class.
  - submitting created a pending request with the right role (a passenger for an offer, a driver for a ride request). It is rejected for an unknown or unverified user, a missing or closed posting, your own posting, a duplicate request, or a user who is already in the agreement.
  - accepting creates the agreement (or reuses the existing one) and adds the joiner. It fails if the request isn't pending, the caller isn't the owner, or the posting is closed/full. Taking the last seat marks the offer full. Declining still works when the posting is full.
- **Reviews:** `UserReviewServiceTest` checks that only users who share a ride agreement can review each other, that deleted users keep their existing ratings but can't be reviewed, that comments are shown anonymously, and that your own review is included on your own profile.
- **Transactions:** `RideWriterTransactionTest` wraps the writer in a real transaction proxy and checks that the two legs of a round trip commit together or roll back together.
- **Geocoding:** `NominatimGeocoderTest` mocks the HTTP client and clock, so the real service is never called. It checks that only Canadian, confident matches are accepted, and that results are cached and expire. It also checks that failures aren't cached, that calls are spaced out, and that concurrent identical lookups are merged.
- **Email:** `EmailServiceTest` checks the sender, recipient and body, and that SMTP failures reach the caller.

### Controller tests

Each controller has a `@WebMvcTest` with `@Import(SecurityConfiguration.class)`, so the real security rules apply. That config ends with `anyRequest().denyAll()`, so a test fails if an endpoint is accidentally left open. Services are replaced with `@MockitoBean`, and a logged-in session is simulated.

Instead of testing business logic (the unit tests do that), these tests check the web layer around it:

- **Access:** a request without a session gets 401 and never reaches the service, and wrong HTTP methods and unknown paths are refused.
- **Input:** invalid or malformed input is rejected with 400 before the service is called.
- **Outcomes:** the status code matches what happened: 2xx for success (204 for deletes), 403 for a non-owner or an unverified or deleted account, 404 for missing records, and 409 for conflicts such as a duplicate email or a join request that isn't pending.
- **Responses:** the JSON fields match what the frontend expects, and errors don't expose internal details to the client. The dashboard test asserts the exact field count so nothing new leaks into the response.

### Integration tests

11 classes use `@SpringBootTest` against a real PostgreSQL database: the dashboard service and repository, `RideRequestParticipantsTest`, `UserRepositoryImplTest`, the email verification service, `JoinRequestIntegrationTest`, `RideReportIntegrationTest`, and `UserReportIntegrationTest`, `UserReviewIntegrationTest`,  `RideAgreementRepositoryImplTest`, and `JoinRequestRepositoryImplTest`. We don't use H2 or Testcontainers, so the SQL runs on the same engine we deploy on.

These tests cover the following:

- **Dashboard:** covers email matching with different case and spaces, an unjoined listing, a joined agreement with its drivers and passengers, round-trip legs under one agreement, the creator appearing once, members ordered by name, and no data from other users. It also checks owner cancellation: cancelling a round-trip offer cancels both legs, and cancelling a round-trip request asks for confirmation first, then cancels both legs without deleting the members.
- **Users:** saving and loading every field, updating, deleting, defaults such as avatar colour, and concurrent creates not overwriting an account.
- **Ride participants:** an owner alone doesn't count as another participant, and a member on the return leg is detected from either leg.
- **Join requests:** `JoinRequestRepositoryImplTest` tests the join request repository one method at a time, `JoinRequestIntegrationTest` tests cross-class feature flows. Covers saving a join request and finding it again by id/posting, changing a request's status, counting members by role, marking an offer or ride request full (both legs of a round trip, and never reopening an archived offer), checking membership from either leg, listing only the owner's pending requests, and leaving a ride. Leaving removes only that member and reopens a full posting setting the status to open.
- **Ride reports:** a full request through the real endpoint and database. Passengers can report a driver and drivers can report a passenger. Reports need confirmation, a valid category, and at most 1000 characters. Rides can only be reported after its scheduled time, and can only be reported for occurrences before a cancellation.
- **Chat reports:** a user can report the other person in a conversation, can optionally attach a ride the two of them share (rides that aren't shared are rejected), retries only create one report, user reporting must be logged in.
- **Reviews:** a review can be saved and updated and returns the average rating plus anonymous comments. Clearing a comment keeps the rating in the average but removes it from the comments. Users who never shared a ride agreement can't review each other.
- **Email verification:** the real service with only the mail sender mocked, so no emails are sent.

Tests clean up after themselves, either with `@Transactional` or with `DashboardTestData`, a shared helper that creates users and listings and deletes them afterwards.

In CI, the database only gets tables for JPA entities (`create-drop`). The dashboard queries use `JdbcTemplate`, so those tests load `ci_ride_agreements_schema.sql` with `@Sql` to create the ride tables if they don't exist. In total, 9 classes load `ci_ride_agreements_schema.sql`, and `UserReviewIntegrationTest` loads a reviews schema, `ci_user_reviews_schema.sql`

## Frontend

Tools: `flutter_test` and `http/testing` (`MockClient`) and `integration_test`. Tests are in `frontend/test`, grouped by feature (`auth`, `dashboard`, `join_rides`, `messages`, `profile`, `map`, `ride_offer`, `ride_request`, `core`).

Most features follow the same pattern, and each layer tests something different:

- **Service tests** use `MockClient` to fake HTTP responses. They check the request that gets sent (URL, method, body) and how responses and errors are parsed.
- **Controller tests** use a fake service (e.g. `FakeDashboardService`). They check state and error handling: loading flags, listeners being notified, and the right message for each HTTP status (400, 401, 500, unknown). They also check that input is trimmed, blank optional fields become null, and that the right times are sent for arriving, departing and round-trip rides.
- **Widget tests** render the page with a fake service. They check form validation, weekday selection, what the user sees for loading, empty and error states, and what happens on taps.
- **Validator tests** cover form rules for auth and profile.

By feature:

- **Auth:** registration, login and email verification, validators, and the session gate that decides between login, verification and the app. It also checks that a 401 clears a cached session, and that a server failure offers a retry instead of logging out.
- **Dashboard:** the filtering and visibility rules, the page layout, the service parsing, and the owner flows for editing and cancelling an offer. It also covers the pending join requests dialog, where an owner accepts or declines requests (the buttons are disabled while one is processing, and a full ride shows a message), and passenger reporting from a profile. Members can also leave an arrangement from the dashboard: it asks for confirmation, refreshes afterwards, and if leaving fails the ride stays visible and an error is shown.
  - the ride logic behind the page is unit tested separately in `dashboard_ride_actions_test.dart`: grouping round trips, working out which legs the user can edit, checking edit details against the dashboard, and reporting eligibility.
- **Join requests:** the service posts to the right endpoint for offers and for ride requests, parses the owner's pending list, and surfaces the backend's reason code on accept, decline or failure. The controller turns each error code (already requested, already joined, closed posting, own posting, unverified user and so on) into a good message for the user and blocks a second submission while one is in progress.
- **Ride offers and requests:** creating each ride type, the forms, and parsing the created-ride summaries from real JSON.
- **Profile:** viewing, editing and deleting an account, the service that loads a user's review summary, and the profile popup. The popup has a loading state and a retry, offers a message button for other users, and handles ratings/reviews.
- **Messages:** the inbox, previews and unread counts, opening a chat and sending a message, and reporting a user from a chat.
- **Map:** loading both offers and requests, parsing rides and their locations, grouping nearby rides into numbered markers, the filter bar plus applying the filters, the ride details sheet and the cluster picker, the error dialog with retry, joining postings, cancelling join requests, and opening a poster's profile.
- **Core:** app shell navigation, the collapsible sidebar, and session storage.

### Browser integration tests

The browser integration tests live in `frontend/integration_test/` (30 tests). They run the real app in Chrome with Flutter's integration_test package, through ChromeDriver. They don't call our real API. `test_driver/run_registration_with_mock.dart` starts a small local mock backend, points the app at it with `API_BASE_URL`, and then runs `flutter drive`. The mock has a fixed test account and a handful of endpoints (login, register, email verification and creating ride offers and requests), and it returns set responses for specific inputs, such as a duplicate email.

- **Registration form:** a signed-out app opens the login page and can reach registration. An empty form shows the required-field errors, a full email address is rejected (only the UMNetID is accepted), and passwords that are too short or missing an uppercase letter, a lowercase letter or a number are rejected.
- **Registration responses:** a duplicate email and a server error each show the right message, the user stays on the form, and the button works again afterwards.
- **Email verification:** a wrong code shows an error, and the correct code opens the home page.
- **Ride offer and ride request forms:** submitting an empty form shows the required field errors, and a missing arrival time, departure time, seat count, or day each shows its appropriate message. To campus shows only the arrival selector, from campus shows only the departure selector, and round trips show both. A valid form is sent with the right fields and then resets, reset clears the form, and a server error keeps the form filled and shows no success.

## Coverage

The backend uses JaCoCo, configured in `pom.xml`. The agent attaches during `test` and the report is generated in the `verify` phase. The frontend uses `flutter test --coverage` and `genhtml`.

Where to find the reports:

- **On GitHub:** open the run in the Actions tab and scroll to Artifacts at the bottom. `flutter-coverage` (from Flutter CI) contains `html/index.html`, and `backend-coverage` (from Backend CI) contains `index.html`. Download, unzip and open the HTML files in a browser.
- **Locally, frontend:** run `flutter test --coverage` in `frontend/`. The raw data is `frontend/coverage/lcov.info`. For the HTML version, run `genhtml coverage/lcov.info --output-directory coverage/html` (needs `lcov` installed) and open `frontend/coverage/html/index.html`.
- **Locally, backend:** run `./mvnw verify` in `backend/` and open `backend/target/site/jacoco/index.html`.

The frontend report comes from `flutter test`, so it covers the unit and widget tests but not the integration tests.
