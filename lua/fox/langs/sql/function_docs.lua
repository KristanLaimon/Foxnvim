local common = {
	COUNT = {
		"COUNT(*) counts rows, including rows containing NULL; COUNT(column) ignores NULL. DISTINCT counts unique non-NULL values. With GROUP BY, each result describes one group.",
		"SELECT COUNT(*) AS all_orders, COUNT(shipped_at) AS shipped FROM orders;\nSELECT customer_id, COUNT(DISTINCT product_id) FROM orders GROUP BY customer_id;",
	},
	SUM = {
		"Adds non-NULL values in each group. An empty input or a group containing only NULL normally returns NULL; use COALESCE when zero is appropriate. Numeric result types and overflow behavior vary by engine.",
		"SELECT customer_id, SUM(total) FROM orders GROUP BY customer_id;\nSELECT COALESCE(SUM(total), 0) FROM orders WHERE customer_id = 42;",
	},
	AVG = {
		"Calculates the mean of non-NULL values. NULL values do not contribute to either the sum or the count. Result type and conversion of non-numeric input depend on the engine.",
		"SELECT AVG(total) FROM orders;\nSELECT customer_id, AVG(total) FROM orders GROUP BY customer_id;",
	},
	COALESCE = {
		"Returns the first non-NULL argument; returns NULL if all arguments are NULL. Useful for display defaults and aggregate results. The arguments must have types compatible with the engine's type rules.",
		"SELECT COALESCE(nickname, display_name, 'Anonymous') FROM customers;\nSELECT COALESCE(SUM(total), 0) FROM orders;",
	},
	NULLIF = {
		"Returns NULL when the two arguments compare equal; otherwise returns the first argument. This can prevent division by zero, although numeric division and result types still depend on the engine.",
		"SELECT NULLIF(status, 'unknown') FROM orders;\nSELECT total / NULLIF(quantity, 0) FROM orders;",
	},
	ROW_NUMBER = {
		"Numbers rows starting at 1 within each partition. ORDER BY in OVER determines the numbering; add a unique tie-breaker for stable results. Without PARTITION BY, the entire result is one partition.",
		"SELECT customer_id, total, ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY total DESC, id) AS position FROM orders;",
	},
	RANK = {
		"Numbers rows by their ordering within each partition. Tied rows share a rank, and the next rank skips the number of tied rows; for values 100, 100, 90 the ranks are 1, 1, 3.",
		"SELECT id, total, RANK() OVER (ORDER BY total DESC) AS sales_rank FROM orders;",
	},
	DENSE_RANK = {
		"Numbers rows by their ordering within each partition. Tied rows share a rank, but the next rank has no gap; for values 100, 100, 90 the ranks are 1, 1, 2.",
		"SELECT id, total, DENSE_RANK() OVER (ORDER BY total DESC) AS sales_rank FROM orders;",
	},
	LAG = {
		"Reads a value from an earlier row in the same window partition. The default offset is 1; the optional default is used when that row does not exist, not when its value is NULL. Specify a deterministic window order.",
		"SELECT customer_id, total, LAG(total) OVER (PARTITION BY customer_id ORDER BY id) AS previous_total FROM orders;\nSELECT id, LAG(total, 2, 0) OVER (ORDER BY id) FROM orders;",
	},
	LEAD = {
		"Reads a value from a later row in the same window partition. The default offset is 1; the optional default is used when that row does not exist, not when its value is NULL. Specify a deterministic window order.",
		"SELECT customer_id, total, LEAD(total) OVER (PARTITION BY customer_id ORDER BY id) AS next_total FROM orders;\nSELECT id, LEAD(total, 2, 0) OVER (ORDER BY id) FROM orders;",
	},
}

local engines = {
	mysql = {
		CURDATE = {
			"Returns the current date in the session time zone, fixed for the statement. The result is date-like in string context and numeric in numeric context. CURRENT_DATE is a synonym.",
			"SELECT CURDATE();\nSELECT CURDATE() + INTERVAL 7 DAY;\nSELECT * FROM orders WHERE created_at >= CURDATE();",
		},
		NOW = {
			"Returns the date and time at the start of the statement in the session time zone. Optional fractional-seconds precision ranges from 0 to 6. It differs from a clock that changes during execution.",
			"SELECT NOW(), NOW(6);\nSELECT * FROM orders WHERE created_at >= NOW() - INTERVAL 1 DAY;",
		},
		DATE_FORMAT = {
			"Formats a date or datetime as text using percent directives. For example, %Y is a four-digit year, %m a two-digit month, and %d a two-digit day. Formatting is for presentation; keep date values for date comparisons.",
			"SELECT DATE_FORMAT('2026-10-27', '%Y-%m-%d');\nSELECT DATE_FORMAT(NOW(), '%Y-%m') AS month;",
		},
		DATE_ADD = {
			"Adds an INTERVAL to a date or datetime. The unit is SQL syntax, not a quoted string; negative values subtract. Month arithmetic adjusts dates that do not exist in the destination month.",
			"SELECT DATE_ADD('2026-01-15', INTERVAL 7 DAY);\nSELECT DATE_ADD('2026-01-31', INTERVAL 1 MONTH);\nSELECT DATE_ADD(NOW(), INTERVAL -2 HOUR);",
		},
		DATEDIFF = {
			"Returns date1 minus date2 in whole calendar days; time portions are ignored. Use TIMESTAMPDIFF for units such as hours or minutes.",
			"SELECT DATEDIFF('2026-10-27', '2026-10-01'); -- 26\nSELECT DATEDIFF('2026-10-01', '2026-10-27'); -- -26",
		},
		TIMESTAMPDIFF = {
			"Returns finish minus start as an integer in the specified unit, such as MINUTE, HOUR, DAY, or MONTH. The unit is a keyword, and incomplete units are not returned as fractions.",
			"SELECT TIMESTAMPDIFF(HOUR, '2026-10-01 10:00:00', '2026-10-01 12:30:00'); -- 2\nSELECT TIMESTAMPDIFF(DAY, created_at, NOW()) FROM orders;",
		},
		CONCAT = {
			"Joins arguments into one string. If any argument is NULL, the result is NULL. Use CONCAT_WS to skip NULL values or COALESCE for an explicit replacement.",
			"SELECT CONCAT('Fox', 'Vim');\nSELECT CONCAT(first_name, ' ', COALESCE(last_name, '')) FROM customers;",
		},
		CONCAT_WS = {
			"Joins values with a separator and skips NULL values after the separator, but does not skip empty strings. A NULL separator makes the result NULL.",
			"SELECT CONCAT_WS(', ', 'fox', NULL, 'sql'); -- fox, sql\nSELECT CONCAT_WS(' ', first_name, last_name) FROM customers;",
		},
		GROUP_CONCAT = {
			"Concatenates non-NULL values per group; returns NULL if there are none. DISTINCT removes duplicates, ORDER BY controls order, and SEPARATOR changes the delimiter. Results can be truncated by group_concat_max_len.",
			"SELECT GROUP_CONCAT(DISTINCT name ORDER BY name SEPARATOR ', ') FROM customers;\nSELECT customer_id, GROUP_CONCAT(id ORDER BY id) FROM orders GROUP BY customer_id;",
		},
		JSON_EXTRACT = {
			"Extracts data from a JSON document using one or more MySQL JSON paths. A single matching scalar is returned as JSON; use JSON_UNQUOTE when SQL text is needed. Missing paths return NULL.",
			'SELECT JSON_EXTRACT(\'{"name":"fox","tags":["sql"]}\', \'$.name\');\nSELECT JSON_UNQUOTE(JSON_EXTRACT(\'{"name":"fox"}\', \'$.name\'));\nSELECT JSON_EXTRACT(\'{"tags":["sql"]}\', \'$.tags[0]\');',
		},
	},
	postgres = {
		NOW = {
			"Returns the start time of the current transaction as timestamp with time zone. Repeated calls within that transaction return the same value; CLOCK_TIMESTAMP() reads the changing wall clock.",
			"SELECT NOW(), CLOCK_TIMESTAMP();\nSELECT * FROM orders WHERE created_at >= NOW() - INTERVAL '7 days';",
		},
		DATE_TRUNC = {
			"Truncates a timestamp or interval to the specified precision, such as hour, day, or month. For timestamp with time zone, truncation uses the session time zone unless a time zone is supplied.",
			"SELECT DATE_TRUNC('month', TIMESTAMP '2026-10-27 15:30:00');\nSELECT DATE_TRUNC('day', NOW());\nSELECT DATE_TRUNC('day', NOW(), 'UTC');",
		},
		EXTRACT = {
			"Extracts a field using SQL's field FROM source syntax. Fields include YEAR, MONTH, DAY, EPOCH, and DOW. EPOCH has different interpretations for timestamps with and without time zones.",
			"SELECT EXTRACT(YEAR FROM DATE '2026-10-27');\nSELECT EXTRACT(DOW FROM DATE '2026-10-27');\nSELECT EXTRACT(EPOCH FROM INTERVAL '2 hours');",
		},
		AGE = {
			"Returns a symbolic interval expressed in years, months, and days. With two arguments it subtracts the second timestamp from the first; one argument compares the current date with the supplied timestamp. This is calendar arithmetic, not a fixed number of elapsed seconds.",
			"SELECT AGE(TIMESTAMP '2026-10-27', TIMESTAMP '2000-01-01');\nSELECT AGE(TIMESTAMP '2000-01-01');",
		},
		CONCAT = {
			"Converts arguments to text and joins them, ignoring NULL arguments. This differs from the || operator, which yields NULL when an operand is NULL.",
			"SELECT CONCAT('fox', NULL, 'sql'); -- foxsql\nSELECT CONCAT(first_name, ' ', last_name) FROM customers;",
		},
		STRING_AGG = {
			"Joins non-NULL values in each group with a delimiter. ORDER BY inside the aggregate controls input order. Like most PostgreSQL aggregates, it returns NULL when there are no input rows.",
			"SELECT STRING_AGG(name, ', ' ORDER BY name) FROM customers;\nSELECT customer_id, STRING_AGG(CAST(id AS text), ', ' ORDER BY id) FROM orders GROUP BY customer_id;",
		},
		ARRAY_AGG = {
			"Collects input values, including NULL, into an array. ORDER BY inside the aggregate controls the array order. No input rows produce NULL rather than an empty array.",
			"SELECT ARRAY_AGG(id ORDER BY id) FROM orders;\nSELECT customer_id, ARRAY_AGG(total ORDER BY id) FROM orders GROUP BY customer_id;",
		},
		JSONB_BUILD_OBJECT = {
			"Builds a jsonb object from alternating keys and values. Keys are converted to text and cannot be NULL; values are converted to JSON. Use -> for a JSON value and ->> for text extraction.",
			"SELECT JSONB_BUILD_OBJECT('name', 'fox', 'active', true);\nSELECT JSONB_BUILD_OBJECT('id', id, 'total', total) FROM orders;",
		},
		GENERATE_SERIES = {
			"Returns a set of values from start through stop, inclusive when reached. A numeric step defaults to 1; timestamp series require an interval step. A step pointing away from the stop produces no rows.",
			"SELECT * FROM GENERATE_SERIES(1, 5);\nSELECT * FROM GENERATE_SERIES(10, 2, -2);\nSELECT * FROM GENERATE_SERIES(TIMESTAMP '2026-10-01', TIMESTAMP '2026-10-03', INTERVAL '1 day');",
		},
	},
	sqlite = {
		DATE = {
			"Returns YYYY-MM-DD text. SQLite has no date storage type: inputs can be ISO-8601 text or Julian days, and Unix seconds require a modifier such as 'unixepoch'. 'now' is UTC; modifiers apply from left to right.",
			"SELECT DATE('now');\nSELECT DATE('2026-10-27', 'start of month', '+1 month', '-1 day');\nSELECT DATE(0, 'unixepoch');",
		},
		DATETIME = {
			"Returns date and time as text. 'now' uses UTC; the localtime modifier converts UTC to local time. Use the unixepoch modifier for Unix seconds, and apply modifiers in the intended order.",
			"SELECT DATETIME('now');\nSELECT DATETIME('now', 'localtime');\nSELECT DATETIME(0, 'unixepoch');",
		},
		STRFTIME = {
			"Formats a time value as text using SQLite percent substitutions. %Y, %m, %d, %H and %M are common; unsupported substitutions return NULL, and supported directives depend on SQLite version.",
			"SELECT STRFTIME('%Y-%m', '2026-10-27');\nSELECT STRFTIME('%Y-%m-%d %H:%M', 'now');\nSELECT STRFTIME('%Y', created_at) FROM orders;",
		},
		JULIANDAY = {
			"Returns a Julian day number as a floating-point value. Subtract two values for elapsed days, including fractional days; multiply by 24 for hours. This differs from a calendar-aware TIMEDIFF.",
			"SELECT JULIANDAY('2026-10-27') - JULIANDAY('2026-10-01'); -- 26.0\nSELECT (JULIANDAY('2026-10-01 12:00') - JULIANDAY('2026-10-01 00:00')) * 24;",
		},
		TIMEDIFF = {
			"Returns a human-readable calendar difference between two time values, accounting for varying month and year lengths. Available since SQLite 3.43. It does not accept modifiers, so raw Unix timestamps cannot be supplied directly; subtract JULIANDAY or UNIXEPOCH values for elapsed time.",
			"SELECT TIMEDIFF('2026-10-27', '2026-10-01');\nSELECT JULIANDAY('2026-10-27') - JULIANDAY('2026-10-01');",
		},
		LENGTH = {
			"For text, counts Unicode code points before the first NUL character; for blobs, counts bytes. This is not necessarily the number of visible characters or UTF-8 bytes.",
			"SELECT LENGTH('fox'); -- 3\nSELECT LENGTH(X'00FF'); -- 2",
		},
		SUBSTR = {
			"Extracts part of a string using one-based positions. A negative start counts from the end; omitting length returns the remainder. For text, positions count characters; for blobs, they count bytes.",
			"SELECT SUBSTR('foxvim', 4, 3); -- vim\nSELECT SUBSTR('foxvim', -3); -- vim\nSELECT SUBSTR('foxvim', 1, 3); -- fox",
		},
		GROUP_CONCAT = {
			"Concatenates non-NULL values per group, using a comma by default or an optional separator. Without an aggregate ORDER BY, input order is arbitrary. SQLite's DISTINCT form accepts a single argument.",
			"SELECT GROUP_CONCAT(name, ', ') FROM customers;\nSELECT customer_id, GROUP_CONCAT(id) FROM orders GROUP BY customer_id;\nSELECT GROUP_CONCAT(DISTINCT name) FROM customers;",
		},
		TOTAL = {
			"Adds non-NULL numeric values and always returns floating point. Unlike SUM, TOTAL returns 0.0 for no non-NULL input and does not raise integer overflow. Floating-point arithmetic can lose precision.",
			"SELECT TOTAL(total) FROM orders;\nSELECT TOTAL(total), SUM(total) FROM orders WHERE 1 = 0; -- 0.0, NULL",
		},
		JSON_EXTRACT = {
			"Extracts one or more paths from JSON. With one path to a scalar, SQLite returns an SQL NULL, TEXT, INTEGER, or REAL; arrays and objects return JSON text. Multiple paths return a JSON array. A missing path returns NULL.",
			"SELECT JSON_EXTRACT('{\"name\":\"fox\"}', '$.name'); -- SQL text\nSELECT JSON_EXTRACT('{\"tags\":[\"sql\"]}', '$.tags[0]');\nSELECT JSON_EXTRACT('{\"a\":1,\"b\":2}', '$.a', '$.b');",
		},
	},
}

return { common = common, engines = engines }
