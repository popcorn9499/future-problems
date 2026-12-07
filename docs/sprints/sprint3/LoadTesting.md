# Load Testing

## Tools used and test environment

The load test used Apache JMeter 5.6.3 on a laptop running Windows 11, sending HTTPS traffic over home Wi-Fi to our test deployment.

**Load-testing tool:** Apache JMeter 5.6.3

**Client machine:** The load test used Apache JMeter 5.6.3 on a laptop running Windows 11, sending HTTPS traffic over home Wi-Fi to our test deployment.

**Client network:** Home Wi-Fi over public internet

**System under test:** [GoBison test deployment](https://test.gobison.popicraft.net) (port 443, HTTPS)

**Test accounts:** 52 pre-created, email-verified accounts named loadtest, all sharing same test password.

## Load test script/configuration

The test is defined in the JMeter file called “GoBison_load_test.jmx” and a CSV file storing the columns for importing the test users into our database called “supabase_users_import.csv”. This folder is stored in the “load testing” folder inside our project [here](<../../../load testing>).

The workload simulates riders and drivers using the app as they normally would, plus two scripted concurrency checks, and exercises 26 of the API's 31 endpoints.

## Workload/scenario tested

The workload ran 21 simulated students for 10 minutes at a sustained 288 requests per minute, with a request mix, pacing and test data based loosely on how students might use our carpooling application.

The following is our user groups and what they do including the total per group:

**Riders:** With a total of 15, browse ride offers, view drivers, message them, join offers, post ride requests and chat.

**Drivers:** With a total of 5, Browse ride requests, view riders, message them, join requests as driver, post ride offers, accept or reject joins.

**Account lifecycle:** With 1 total, registers a new account, logs in, views and edits the profile, and submits a wrong verification code.

**Race tests A and B:** With 6 each for a total of 12, involved scripted concurrency checks where 5 users join one listing and all accepts are released at the same instant.

## Request rate

Work arrived steadily at 4.81 requests per second (288 per minute). Each rider and driver sent about 14 requests per minute, specifically one request, then an average 4-second pause, with 20 riders and drivers at that pace giving a designed rate of about 280 requests per minute. The account-lifecycle user added about 3 requests per minute, and the two race tests added a burst of about 45 requests within a few seconds, 2 minutes into the run.

## Scenario mix

The following are all user activities, the total requests, and the percentage from the total. Altogether, there was a total of 2869 requests:

**Messaging (inbox, open chat, mark read, send):** 740 requests, 25.8% total.

**Log in, log out, own profile:** 680 requests, 23.7% total.

**Browse and search rides:** 633 requests, 22.1% total.

**View profiles and reviews:** 348 requests, 12.1% total.

**Dashboard:** 221 requests, 7.7% total.

**Join, withdraw, accept, reject rides:** 127 requests, 4.4% total.

**Post ride requests and offers:** 87 requests, 3.0% total.

**Edit profile, review, leave a ride:** 24 requests, 0.8% total.

**Register and verify email:** 9 requests, 0.3% total.

Reading takes up the majority: browsing, profile views, the dashboard and reading messages make up most traffic. Requests that change a ride's state are 7.5% of the total.

Each rider and driver session follows this sequence, with random choices:

1. Log in, then load the dashboard and the user's own profile.
2. Browse listings 2 to 4 times with a random filter combination: none, city, city and day, or city, day and time.
3. View the poster's profile and reviews (35% of browses).
4. Message the poster (25% of sessions), join the ride (30%), and withdraw 15% of those joins.
5. Post a new ride request (riders) or ride offer (drivers) (40%).
6. Accept (65%) or reject (35%) up to two pending join requests on the user's own postings.
7. Open the inbox, open a conversation, mark it read and send 1 to 3 messages; load older messages 20% of the time.
8. Occasionally review a co-rider (8%), leave a ride arrangement (5%) or edit the profile (5%).
9. Log out; 5% of sessions then confirm the old session is rejected (expects 401).

## Pacing and think time

Riders and drivers wait a uniformly random 2.5 to 5.5 seconds before every request, with the account-lifecycle user waiting 15 to 25 seconds between steps as signing up is a much slower activity.

## Test data

**Accounts:** 52 pre-created, verified accounts. Each new session takes the next account from a pool of 30 riders or 10 drivers, so the run's 228 rider and driver sessions cycled through all 40 several times. The race tests use 12 separate accounts. The lifecycle user registers a brand-new account with a random email each time.

**Listings:** every new ride gets a random type (arriving, departing or round trip), 1 to 5 random weekdays, times on 15-minute steps and, for offers, 1 to 4 seats. All rides use one address (42 Frederick Avenue, Winnipeg) which the backend's address lookup is guaranteed to accept.

**Interactions:** the ride to view, message or join is picked at random from each browse result. Only rides and people from other test accounts are chosen, so no real user is contacted, although browsing still loads every listing.

**Messages:** text is drawn from 10 messages with a random suffix where 5% are long messages of about 900 characters.

## Duration and ramp-up

The test measured sustained behaviour over 10 minutes rather than a short burst. Users arrived gradually, except in the race tests, where simultaneous arrival was the point.

- During ramp-up which was between 0-60 seconds, the amount of active users rises from 1 to 21, with the lifecycle user starts immediately, and a rider or driver joining about every 3 seconds.
- During the sustained load, which was between 60-600 seconds, the amount of active users sits at 21.
- For the Race-test burst which was started around the 120 second mark and lasted for a few seconds, the amount of active users totalled at 33, with 12 race users starting together.

## Course baseline

Our system met the course baselines, with 21 concurrent users, reaching 33 during our race tests. We also met the 200 requests per minute baseline, with 288 requests per minute. One additional target, is that our error rate was below 1% for these tests, sitting at 0.73%.

## Relevant results

The run completed a total of 2871 requests at 4.81 requests per second, with a 0.73% error rate, and with 95% of requests answered within 226ms. The p90 response time was 190ms, p95 was 226ms, and p99 was 338ms.

## Bottlenecks, limitations and, notable observations

A notable bottleneck is the fact that authentication is our slowest operation, with registration taking about 1 second with a p95 of 1292ms. Login had a median of 143ms, with 5 simultaneous logins reaching 1.4 seconds. Additionally, browsing returns every matching listing, so response times could grow with the total number of rides in our system. The 2988ms request was a browse request interestingly.

Some limitations include the fact that the client we used ran JMeter on a laptop over home Wi-Fi, meaning that times included varying internet latency. Since we also used our test deployment, it may not replicate the exact numbers for our production deployment as well.

One exceptionally notable observation is that when 5 join requests on a 2-seat offer were accepted at the same instant, 3 succeeded. This is unexpected behaviour that may need to be fixed.

## Conclusion

GoBison met the course baseline, sustaining 21 concurrent users, rising to 33, at 288 requests per minute, with a 0.73% error rate. Half of all requests completed within 82ms and 95% within 226ms, so typical users would find the app responsive at this load. Performance does not seem to be the limiting factor for us, but concurrency may need to be prioritized. Performance improvements on our browse endpoint which grows with every new listing is important to consider, as well as login latency when many users sign in at once.
