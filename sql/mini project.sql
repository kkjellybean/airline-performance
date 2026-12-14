USE FAA;

-- Dataset: September 2023 Airline Performance Data
-- Total records: 569338
-- Canceled flights: 7058
-- Non-canceled flights: 562280

-- Data Validation:
-- The original CSV and MySQL record counts match.
-- All 6618 missing departure delay values in the
-- original CSV belong to canceled flights.
-- Import warnings were not fully resolved.

-- 1) Find maximal departure delay in minutes for each airline. Sort results from smallest to largest maximum delay. Output airline names and values of the delay
SELECT
    a.Name AS airline_name,
    MAX(f.DepDelay) AS max_departure_delay
FROM al_perf AS f
JOIN L_AIRLINE_ID AS a
    ON f.DOT_ID_Reporting_Airline = a.ID
GROUP BY a.ID, a.Name
ORDER BY max_departure_delay ASC;
-- Q1: Number of rows returned: 15

-- 2)Find maximal early departures in minutes for each airline. Sort results from largest to smallest. Output airline names.
SELECT
    a.Name AS airline_name,
    MAX(-f.DepDelay) AS max_early_departure
FROM al_perf AS f
JOIN L_AIRLINE_ID AS a
    ON f.DOT_ID_Reporting_Airline = a.ID
WHERE f.DepDelay < 0
GROUP BY a.ID, a.Name
ORDER BY max_early_departure DESC;
-- Q2: Number of rows returned: 15

-- 3)Output the day of the week names, number of flights and ranks in the rank increasing order.
-- Exclude canceled flights to count only operated flights.
SELECT
    w.Day AS day_of_week,
    COUNT(*) AS number_of_flights,
    RANK() OVER (
        ORDER BY COUNT(*) DESC
    ) AS flight_rank
FROM al_perf AS f
JOIN L_WEEKDAYS AS w
    ON f.DayOfWeek = w.Code
WHERE f.Cancelled = 0
GROUP BY w.Code, w.Day
ORDER BY flight_rank ASC;
-- Q3: Number of rows returned: 7


-- 4) Find the airport that has the highest average departure delay among all airports. Consider 0 minutes delay
-- for flights that departed early. Output one line of results: the airport name, code, and average delay.
SELECT
    a.Name AS airport_name,
    a.Code AS airport_code,
    AVG(
        CASE
            WHEN f.DepDelay < 0 THEN 0
            ELSE f.DepDelay
        END
    ) AS avg_departure_delay
FROM al_perf AS f
JOIN L_AIRPORT AS a
    ON f.Origin = a.Code
WHERE f.Cancelled = 0
GROUP BY a.Code, a.Name
ORDER BY avg_departure_delay DESC
LIMIT 1;
-- Q4: Number of rows returned: 1

-- 5) For each airline find an airport where it has the highest average departure delay. Output an airline name, a
-- name of the airport that has the highest average delay, and the value of that average delay.
-- Treat early departures as zero delay, consistent with Q4.
-- Break ties using airport code.
WITH airport_delays AS (
    SELECT
        a.Name AS airline_name,
        p.Name AS airport_name,
        p.Code AS airport_code,
        AVG(GREATEST(f.DepDelay, 0)) AS avg_departure_delay
    FROM al_perf AS f
    JOIN L_AIRLINE_ID AS a
        ON f.DOT_ID_Reporting_Airline = a.ID
    JOIN L_AIRPORT AS p
        ON f.Origin = p.Code
    WHERE f.Cancelled = 0
    GROUP BY a.ID, a.Name, p.Code, p.Name
),
ranked_delays AS (
    SELECT *,
        ROW_NUMBER() OVER (
            PARTITION BY airline_name
            ORDER BY avg_departure_delay DESC, airport_code
        ) AS delay_rank
    FROM airport_delays
)
SELECT
    airline_name,
    airport_name,
    avg_departure_delay
FROM ranked_delays
WHERE delay_rank = 1
ORDER BY airline_name;
-- Q5: Number of rows returned: 15



-- 6a) Check if your dataset has any canceled flights.
SELECT
    COUNT(*) AS cancelled_flights
FROM al_perf
WHERE Cancelled = 1;
-- Q6a: Number of rows returned: 1

-- 6b) If it does, what was the most frequent reason for each departure airport? Output airport name,
-- the most frequent reason, and the number of cancelations for that reason.
-- Include all cancellation reasons tied for first place.
WITH cancellation_counts AS (
    SELECT
        a.Code AS airport_code,
        a.Name AS airport_name,
        c.Reason AS cancellation_reason,
        COUNT(*) AS cancellation_count
    FROM al_perf AS f
    JOIN L_AIRPORT AS a
        ON f.Origin = a.Code
    JOIN L_CANCELATION AS c
        ON f.CancellationCode = c.Code
    WHERE f.Cancelled = 1
    GROUP BY a.Code, a.Name, c.Reason
),
ranked_cancellations AS (
    SELECT *,
        RANK() OVER (
            PARTITION BY airport_code
            ORDER BY cancellation_count DESC
        ) AS reason_rank
    FROM cancellation_counts
)
SELECT
    airport_name,
    cancellation_reason,
    cancellation_count
FROM ranked_cancellations
WHERE reason_rank = 1
ORDER BY airport_name;
-- Q6b: Number of rows returned: 217

-- 7) Build a report that for each day output average number of flights considering the current and the previous two days.
-- Exclude canceled flights to count only operated flights.
-- Use available preceding days for the first two dates.
WITH daily_flights AS (
    SELECT
        CAST(FlightDate AS DATE) AS flight_date,
        COUNT(*) AS number_of_flights
    FROM al_perf
    WHERE Cancelled = 0
    GROUP BY CAST(FlightDate AS DATE)
)
SELECT
    flight_date,
    number_of_flights,
    AVG(number_of_flights) OVER (
        ORDER BY flight_date
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ) AS moving_avg_3day
FROM daily_flights
ORDER BY flight_date;
-- Q7: Number of rows returned: 30
