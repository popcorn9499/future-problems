# Sprint 3

## Sprint Summary

This sprint, our team focused on making GoBison a safer and more user-friendly experience. We also finished up any high-priority missing functionality and polished existing features. Users can now request to join other people's postings, and posters can reject or decline incoming join requests. We also introduced user-safety focused features like reporting other users, leaving reviews for people in your ride arrangements, and the ability to leave arrangements you're in.

Overall, we managed to complete all of the most important outstanding issues in our project this sprint and believe the app has improved significantly since the previous iteration. As it stands, GoBison allows students to easily find and make carpooling arrangements with their fellow students, offering features such as account creation and verification, making your own ride offers and requests, viewing and joining nearby postings, chatting with other users, leaving ratings and reviews for other carpoolers, viewing and editing profiles, reporting other users, and viewing all of your arrangements and postings in one place.

## Completed work in sprint 3

### New features

- request to join other user's postings and approve/decline incoming join requests on your postings
- report other users in your ride arrangements
- report users that you've chatted with
- leave reviews for users in your ride arrangements
- leave ride arrangements that you've joined
- view other user's profiles from the dashboard and map

### Improvements & fixes

- improved map UI making it more user-friendly
- stopped map page from displaying closed postings
- dashboard now refreshes data appropriately
- refactored large dashboard and map frontend page files
- added unread messages counter to the app sidebar and ordered chats from most to least recent
- when a user deletes their account, their active postings no longer show on the map
- added a map location picker to ride offer/request creation forms
- allow users to cancel their pending join requests
- implemented sprint 2 feedback by reducing duplicate code in backend ride requests and ride offer files
- improved error handling for session timeouts
- added static analysis to both frontend and backend CI workflows

## Testing status

[![Backend Test Status](https://github.com/popcorn9499/future-problems/actions/workflows/backend-ci.yml/badge.svg)](https://github.com/popcorn9499/future-problems/actions/workflows/backend-ci.yml/)
[![Frontend Test Status](https://github.com/popcorn9499/future-problems/actions/workflows/flutter-ci.yml/badge.svg)](https://github.com/popcorn9499/future-problems/actions/workflows/flutter-ci.yml/)

The team currently uses a combination of unit, integration, and frontend widget tests to verify the functionality of our application, and all tests are run upon pushes and pull requests through our CI pipeline.

See our [testing documentation](../../Testing.md) for more details about our testing approach for GoBison.

**Frontend coverage report:**

![frontend coverage report](frontend_coverage_sprint3.png)

**Backend coverage report:**

![backend coverage report](backend_coverage_sprint3.png)

### Regression testing

We run the full regression suite on every push and pull request. Changes to
shared features such as login can affect several workflows, and the full
suite is practical to run. On commit `1ba44b0`, the longest workflow took just under 6 minutes.

- Backend CI runs Maven tests for the API, services, and database layer, plus PMD static analysis.
  For example, the logout test checks that the old session receives HTTP 401
  when it tries to access the account again.
- Flutter CI runs static analysis, unit tests, and widget tests, including
  tests for the dashboard, ride requests, and ride offers.
- Flutter Integration Tests checks registration, email verification, and ride offer/request creation in
  Chrome using a mock backend.

If a test fails, the developer can find the failed assertion in the GitHub
Actions log and reproduce it locally. Pushing a fix runs the suite again.

### Remaining gaps

There are some testing gaps in our project that we are aware of.

Our frontend integration tests only run against a mock, therefore nothing tests the real frontend against the real backend together. We acknowledge that this is not ideal, but time constraints caused us to prioritize other types of tests.

Another frontend gap that exists is the fact that our frontend integration coverage is quite narrow. We lack integration tests for areas like the map and messages, which leaves some elements only covered by widget tests.

One more frontend gap is browser coverage. Our Flutter browser integration tests only run using Chrome, which leaves behaviour on other browsers like Edge or Firefox, untested.

In the backend, we are missing some concurrency tests. We have these tests for user creation and the geocoder, but they are missing for join requests. This means behaviour when two join requests are accepted at the same time is untested. We decided to prioritize adding more tests for other areas in the interest of time, but this proved to be a bad decision as our load testing revealed some odd behaviour when multiple join requests are submitted at the same time. We know now that we cannot leave this kind of behaviour untested.

### Sprint 2 gaps

The following are the testing gaps that we identified at the end of sprint 2, and whether we addressed them or not.

**Layouts only tested at one size:** This gap was addressed somewhat, as we have a few tests now using different sized screens. The map filter bar wraps on a 440px wide screen, the ride request page's pickup map actions fit at 360x640, and the profile popup opens on a phone-sized screen. However, there are still some pages that are not tested on smaller screen sizes and we know that this is a major gap.

**Missing frontend integration tests:** This was addressed, as our frontend integration tests grew from 11 to 30 tests. We do however acknowledge that there is still some missing coverage here (dashboard, map, messages) that should have been addressed.

**Low coverage for ride logic persistence files:** This was addressed, our instruction coverage went from 42% to 82% and our branch coverage went from 17% to 56%. However, it should be noted that there were some new tests added surrounding ride logic to account for new functionality, which may have brought these numbers up. We should also still aim for higher coverage in this area, as 56% branch coverage remains low.

**No performance testing:** This was addressed, as we performed load testing this sprint. See the below section for the approach and results.

**Accessibility testing:** Unfortunately, these tests had to be deferred to prioritize other work this sprint. We acknowledge that these are still important tests, and that if time permitted, they should have been added.

## Load testing

We performed load testing against our completed system this sprint. See the following links for details on our load testing approach, configuration, and findings:

[Load testing report](LoadTesting.md)

[Load testing .jmx file](<../../../load testing/GoBison_load_test.jmx>)

[.csv file used for creating test users](<../../../load testing/seed_accounts.csv>)

## Performance investigation

This sprint, we completed a targeted investigation on the ride filter in our map.

[See the full performance investigation report here.](performance_investigation.md)

## Static analysis

This sprint, our team integrated static analysis tools into our development pipeline. The tools include Flutter analyze and Hyena Dart in the frontend, and PMD static code analyzer in the backend.

[See the details and findings in our static analysis report here.](StaticAnalysis.md)

## Docker/DockerHub

**Published images on DockerHub:**

[Backend on DockerHub](https://hub.docker.com/r/popcorn9499/gobison-backend)

[Frontend on DockerHub](https://hub.docker.com/r/popcorn9499/gobison-frontend)

**Dockerfiles:**

[Frontend Dockerfile](https://github.com/popcorn9499/future-problems/blob/master/deploy/frontend.Dockerfile)

[Backend Dockerfile](https://github.com/popcorn9499/future-problems/blob/master/deploy/backend.Dockerfile)

For runtime configuration and other details, view our [containterized deployment documentation](../../ContainerizedDeployment.md).

## Deployment & CI/CD

[See our live deployment here.](https://gobison.popicraft.net/)

Use the following accounts for testing our application:

**Test account 1:**

- username: test1
- password: Test123!

**Test account2:**

- username: test2
- password: Test123!

[Deployment documentation and CD configuration can be seen here.](../../Deployment.md)

[See our CI documentation and configuration here.](../../Ci.md)

## Final documentation

| Document | Link |
| -------- | -------- |
| README | [Current README](../../../readme.md) |
| Architecture diagram | [Architecture](architecture_sprint3.svg) |
| API documentation  | [Postman API documentation](https://www.postman.com/moreaboutrebekah-4859954/gobison/http-request/mmrfr8n/register-account) |
| Local developer setup | [Flutter frontend documentation](../../Frontend.md) , [Backend documentation](../../Backend.md) |
| Testing documentation  | [Testing.md](../../Testing.md) |
| Deployment/configuration documentation  | [ContainerizedDeployment.md](../../ContainerizedDeployment.md), [Deployment.md](../../Deployment.md) |

## Feedback & reflection

### Feedback addressed since sprint 2

The most important piece of feedback we got during our sprint 2 demo, was to prioritize user safety in the next sprint. We agreed with this feedback, and focused on making GoBison safer for users. We added the ability to review people you carpool with, and this review is then on their public profile for other users to see. Users have an overall rating (out of 5 stars) and individual written reviews on their profiles. This means users can now make more informed decisions when choosing who to carpool with. We also added the ability to report users. A user can report anyone they chat with directly from the messages, and they can also report people that they carpool with. The report can then be reviewed by our group.

We also received lots of useful feedback during cross-team testing, and we tried to address as much of it as possible. Their feedback told us many ways to make our app more user friendly, and influenced us to make this a focus for the final sprint. Our reviewers suggested that we let users know how to contact an administrator if they want to reactivate a deleted account, pointed out that when the session expired we did not have an appropriate error message for users, and brought up an issue with our edit profile functionality where updated details were not being saved properly. We addressed all these issues, and believe these fixes improved our app significantly.

### Final reflection

**Which technical practice had the largest positive impact on project quality?**

The technical practice that had the largest positive impact on our project quality was our pull request review process. We required at least two team members to review every pull request before it could be merged, which helped catch potential bugs, identify design issues, and ensure that changes were understandable to other developers. Having a second reviewer helped the team catch issues the author and first reviewer may have missed. We also established a standardized pull request template requiring contributors to explain the purpose of their changes, list what was modified, provide testing instructions, assess risks, and outline a rollback plan. The checklist also encouraged practices such as updating tests and documentation, checking CI/CD results, and addressing reviewer feedback. This process improved code quality by making changes more transparent and and ensuring that multiple team members understood and evaluated changes before they became part of the shared codebase.

**What design or architecture decision would you make differently if starting again?**

If we started the project again, we would manage database by Flyway at the beginning. We are using this now, but at the start of the project we were manually updating the database schema when changes were needed, which then caused extra changes to our code and tests. Flyway could have automatically applied migration scripts to reduce errors and keep our environments consistent, which would have made things a lot easier for us.

## Known limitations & remaining work

Unfortunately we did not get to finish everything we initially wanted to in this project, this includes both improvements and entire features.

There is one feature that we planned out at the very beginning of the project, that we didn't end up having time to implement. Although we did complete all the core features we initially planned, our stretch feature of ride recommendations wasn't able to be included. We had hoped we would be able to implement recommendation functionality, that could be used as an alternative to our map-based browsing system and showed postings tailored to the current user. Although we do believe this would have improved user experience significantly, time did not permit it.

Although not an entire feature in itself, we had also originally hoped to have some kind of visual map route available to users when looking at their ride arrangements, that would tell them where all the stops in their trip would be located. Unfortunately, we had to defer this improvement due to time constraints.

Another improvement that we unfortunately had to defer, was adding the ability to include end dates in postings. Currently, ride offers and requests are just assumed to repeat indefinitely, at the same times, on the same days. Our group knows this is not ideal, and being able to choose a start and end date for postings would improve user experience. As of right now, users can just cancel their arrangement manually when they no longer want to continue it.

A piece of technical debt that remains is how the dashboard loads agreements. Currently, the dashboard loads every agreement for a user at once. Chat messages are paginated, but the dashboard does not do this. This is fine for our current size, but as the app grows and the longer users are on GoBison, the more this becomes a real problem. The reason this becomes a problem is related to another piece of technical debt present in our project: cancelled arrangements and postings do not expire in any way, and remain in the user's dashboard indefinitely. The dashboard could end up loading a very large amount of arrangements and postings (mostly cancelled) which could become quite slow.
