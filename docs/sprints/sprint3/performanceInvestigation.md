# Performance Investigation: Ride Filter Query

## What we investigated and why

We decided to investigate the ride filter operation on the map, implemented in RideRequestRepositoryImpl.findFiltered(...). It returns open ride requests from other users, optionally filtered by city, ride type, days of week and departure/arrival time windows.
We chose it for two reasons:

- It is one of the most frequently used operations in the app, since every student looking for a ride goes through it.
- Its result size grows with the number of users, so any inefficiency gets worse as the app grows.

## Diagnostic approach and tools

We examined this operation in five stages.

### Stage 1: Supabase Query Performance report 

We first checked the report in the Supabase dashboard. The slowest entry was a catalog query used by the dashboard itself (listing Postgres extensions), not an application query. Our production database also has little real data, so the report could not show how the search query behaves at scale. We then moved to a controlled test environment.

### Stage 2: Static code review

We then examined findFiltered and RideRequestEntity. The entity declares daysOfWeek as an @ElementCollection with default (lazy) fetching, and toDomain() calls EnumSet.copyOf(daysOfWeek). Because findFiltered maps every result through toDomain(), this suggests one extra query per ride (an N+1 pattern). We then thought to test how this affected the number of queries and speed.

### Stage 3: Safe test environment with realistic data

To avoid touching the real database, we created a separate Supabase project named "GoBison Test" and recreated the two relevant tables (ride_requests and ride_request_days) with the same columns, including the PostGIS geography column. We seeded it with SQL using generate_series:
- 100,000 ride requests across five Manitoba cities, with about 70% OPEN and 30% CANCELLED, random times of day, and the three real ride types (ARRIVAL, DEPARTURE, ROUND_TRIP).
- 297,600 rows in ride_request_days, about 3 days per ride, with every ride given at least one day.
- ANALYZE on both tables so the planner had accurate statistics.
  
### Stage 4: Database-level measurement

We ran EXPLAIN (ANALYZE, BUFFERS) in the Supabase SQL editor on the exact SQL Hibernate generates for the basic browse case (user_email <> ? AND status = ?).

### Stage 5: Application-level measurement 

We wrote a temporary Spring Boot test that calls findFiltered directly, with Hibernate statistics enabled (hibernate.generate_statistics=true), and prints the number of rides returned, the number of SQL statements prepared, and the elapsed time. We pointed the backend at the test project using environment variables, so no committed configuration changed. The test used: excluded user `user1@test.edu`, city Winnipeg, ride type ARRIVAL, status OPEN. A check line printing the first ride's description ("Seeded ride ...") confirmed it ran against the seeded test database.

## What we observed

### Database level

For the basic browse query on 100,000 seeded rows:

| Metric | Value |
| -------- | -------- |
| Execution time  | 91,343 ms    |
| Planning time   | 1.535 ms    |
| Rows removed by filter   | 30,079    |
| Buffers   | Shared hit = 2,169  (all served from memory)   |
| Plan   | Filter on user_email and status with no index condition, i.e. a sequential scan [confirm the top line of your plan says Seq Scan]     |

Postgres was behaving reasonably. About 70% of rows match the filter and <> conditions are poor index candidates, so an index would be unlikely to help this query. The database was not the main bottleneck. The query returns every matching row, with no LIMIT, including large columns such as description and location.

### Application level (before the fix)

| Metric | Value |
| --------  | -------- |
| Rides returned | 2,119 |
| SQL statements | 2,120   |
| Total Time | 115,727 ms  |

The statement count is exactly one query for the rides plus one query per ride to load its days. This confirmed the N+1 estimate from the code review. Each of the roughly 2,100 extra queries was a separate network round trip, at about 55 ms each in our setup. The same pattern on the unfiltered browse (about 70,000 rides in the seeded data) would mean about 70,000 extra queries.

## Is the issue fixable within the current project?

The root cause is lazy loading of daysOfWeek combined with a per-row access in toDomain(). It can be fixed inside the existing schema and code without changing the database, the API, or the Flutter client. We decided to try and improve it through batch fetching on the collection. This one-line change loads days for many rides per query. We believed this was the safest and the lowest-risk option.

## What we changed and what we learned

### The change

In RideRequestEntity, we added @BatchSize(size = 100) above the @ElementCollection on daysOfWeek (with the import org.hibernate.annotations.BatchSize). Hibernate now loads days for up to 100 rides in one WHERE request_id IN (...) query. 

Results (same test, same data, same query):
|  | Before | After |
| --------  | -------- | -------- |
| Rides returned | 2,119 | 2,119 |
| SQL statements | 2,120   | 23   |
| Total Time | 115,727 ms  | 5,921 ms    |

The SQL statements executed decreased by approximately 99%, and the total time fell by about 95%. The same 2,119 rides were returned, so behaviour was unchanged.
The ride offer implementation uses the same filter and the same lazily loaded daysOfWeek mapping (backed by ride_offer_days), so we decided to apply the same @BatchSize(size = 100) fix there for consistency.

### What we learned
This investigation showed us that the expected culprit, such as a missing database index or a slow query, was not the actual problem. The database query itself took approximately 91 ms, while the main performance bottleneck was the roughly 2,100 additional queries caused by lazy loading of daysOfWeek. By measuring the total number of SQL statements rather than only their execution time, we were able to identify the N+1 query problem that would otherwise have gone unnoticed. We also learned the importance of testing with realistic data volumes, since using only a few dozen test records would not have exposed the issue or demonstrated how significantly performance could degrade as the number of rides increased.

  
