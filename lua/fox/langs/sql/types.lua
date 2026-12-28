local M = {}

local catalogs = {
	sqlserver = {
		{
			"TINYINT",
			"Unsigned 8-bit integer",
			"Stores whole numbers from 0 through 255 in 1 byte. SQL Server integer types have no UNSIGNED modifier.",
		},
		{ "SMALLINT", "16-bit integer", "Stores whole numbers from -32768 through 32767 in 2 bytes." },
		{
			"INT INTEGER",
			"32-bit integer",
			"Stores whole numbers from -2147483648 through 2147483647 in 4 bytes. INTEGER is a synonym for INT. IDENTITY(seed, increment) can generate values for a column.",
		},
		{
			"BIGINT",
			"64-bit integer",
			"Stores signed 64-bit whole numbers in 8 bytes. Use IDENTITY(seed, increment) when a generated column value is needed.",
		},
		{
			"BIT",
			"Boolean value",
			"Stores 0, 1, or NULL. Converting a nonzero value to BIT produces 1; BIT columns can be packed together for storage.",
		},
		{
			"DECIMAL NUMERIC DEC",
			"Exact decimal",
			"DECIMAL(p,s) stores exact fixed-precision numbers. Precision p is the total number of digits (1 to 38); scale s is the number of digits after the decimal point (0 to p). DECIMAL and NUMERIC are synonyms. Example: DECIMAL(12,2).",
		},
		{
			"MONEY SMALLMONEY",
			"Monetary value",
			"Fixed-scale monetary types with four decimal places. Arithmetic involving these types can introduce rounding or truncation; DECIMAL with an appropriate scale is often preferable for calculations.",
		},
		{
			"FLOAT REAL",
			"Approximate number",
			"Approximate IEEE 754 floating-point numbers. FLOAT(n) uses binary precision; REAL is equivalent to FLOAT(24). Avoid these types for exact decimal amounts.",
		},
		{
			"CHAR VARCHAR",
			"Character string",
			"CHAR(n) is fixed length; VARCHAR(n) is variable length and VARCHAR(MAX) supports large values. The length n is measured in bytes, not characters. Encoding depends on the collation, including UTF-8 collations. Example: VARCHAR(100).",
		},
		{
			"NCHAR NVARCHAR",
			"Unicode string",
			"NCHAR(n) is fixed length; NVARCHAR(n) is variable length and NVARCHAR(MAX) supports large values. The length n counts UTF-16 byte-pairs, not necessarily characters. Prefix Unicode literals with N, for example N'Fox'. Example: NVARCHAR(100).",
		},
		{
			"TEXT NTEXT IMAGE",
			"Deprecated large object",
			"Legacy large-object type scheduled for removal. For new work use VARCHAR(MAX), NVARCHAR(MAX), or VARBINARY(MAX), respectively.",
		},
		{
			"BINARY VARBINARY",
			"Binary string",
			"BINARY(n) stores fixed-length bytes; VARBINARY(n) stores variable-length bytes and VARBINARY(MAX) supports large values. Example: VARBINARY(256).",
		},
		{
			"DATE",
			"Calendar date",
			"Stores a date from 0001-01-01 through 9999-12-31, without time or time zone. An unambiguous ISO-style literal is '2026-12-27'.",
		},
		{
			"TIME",
			"Time of day",
			"Stores a time of day without a date or time zone. TIME(p) accepts fractional-second precision from 0 through 7; the default is 7.",
		},
		{
			"DATETIME2",
			"Date and time",
			"Stores date and time without a time zone, with fractional-second precision from 0 through 7. It has a wider date range and greater precision than DATETIME. Example: DATETIME2(3).",
		},
		{
			"DATETIMEOFFSET",
			"Date, time and offset",
			"Stores a date and time with a UTC offset and fractional-second precision from 0 through 7. The offset is retained, but it is not a named time zone or daylight-saving rule.",
		},
		{
			"DATETIME SMALLDATETIME",
			"Legacy date and time",
			"Stores a date and time without a time zone. DATETIME rounds to .000, .003 or .007 seconds; SMALLDATETIME has minute precision. Prefer DATETIME2 for new work.",
		},
		{
			"ROWVERSION TIMESTAMP",
			"Row version",
			"An automatically generated 8-byte binary version number, useful for optimistic concurrency. TIMESTAMP is a deprecated synonym for ROWVERSION; it is not a date or time.",
		},
		{
			"UNIQUEIDENTIFIER",
			"UUID",
			"Stores a 16-byte GUID. NEWID() generates a GUID; NEWSEQUENTIALID() can be used in a column default where supported.",
		},
		{
			"XML",
			"XML document",
			"Stores XML data. XML can be untyped or associated with an XML schema collection; SQL Server provides XML methods and indexes.",
		},
		{
			"SQL_VARIANT",
			"Variant value",
			"Stores values of supported SQL Server data types together with type metadata. Some types, including large-value types, cannot be stored in SQL_VARIANT.",
		},
		{
			"GEOMETRY GEOGRAPHY",
			"Spatial value",
			"GEOMETRY models planar coordinates; GEOGRAPHY models round-earth coordinates. Spatial reference identifiers and methods determine how spatial operations behave.",
		},
		{
			"HIERARCHYID",
			"Hierarchy position",
			"Compact representation of a position in a tree. The type provides methods to navigate and compare hierarchy positions; it does not enforce a tree relationship by itself.",
		},
		{
			"JSON VECTOR",
			"Version-dependent type",
			"Availability depends on the SQL Server version and platform. Consult the Microsoft reference before using this type in a schema.",
		},
	},
	sqlite = {
		{
			"INTEGER INT TINYINT SMALLINT MEDIUMINT BIGINT INT2 INT8",
			"INTEGER affinity",
			"Integer values use up to 8 bytes on disk. An exact INTEGER PRIMARY KEY aliases the rowid in ordinary rowid tables; INT PRIMARY KEY does not.",
		},
		{
			"TEXT CHARACTER VARCHAR VARYING NCHAR NATIVE NVARCHAR CLOB",
			"TEXT affinity",
			"Text is stored using the database encoding. Lengths such as VARCHAR(255) are not enforced by SQLite; use a CHECK constraint when a limit is required.",
		},
		{
			"BLOB",
			"BLOB affinity",
			"Binary data is stored without text encoding or numeric conversion. An omitted declared type also has BLOB affinity.",
		},
		{
			"REAL DOUBLE FLOAT",
			"REAL affinity",
			"Real values use IEEE 754 binary64 floating point. Floating-point values are approximate; consider scaled integers for exact currency.",
		},
		{
			"NUMERIC DECIMAL BOOLEAN DATE DATETIME STRING",
			"NUMERIC affinity",
			"SQLite has no dedicated boolean or date storage class. NUMERIC affinity may convert well-formed numeric text to INTEGER or REAL. STRING is not a text affinity: use TEXT for strings. Dates can be stored as ISO-8601 text, Julian-day real numbers, or Unix-time integers.",
		},
		{
			"ANY",
			"ANY type",
			"In STRICT tables ANY preserves values and their storage classes exactly. In ordinary tables ANY has NUMERIC affinity and numeric-looking text may be converted.",
		},
	},
	postgres = {
		{ "SMALLINT INT2", "16-bit integer", "Exact signed integer from -32768 to 32767." },
		{ "INTEGER INT INT4", "32-bit integer", "Exact signed integer from -2147483648 to 2147483647." },
		{ "BIGINT INT8", "64-bit integer", "Exact signed 64-bit integer." },
		{
			"SMALLSERIAL SERIAL SERIAL2 SERIAL4 BIGSERIAL SERIAL8",
			"Auto-incrementing integer",
			"Convenience notation that creates an integer column, a sequence and a default. Consider an identity column for SQL-standard syntax.",
		},
		{
			"NUMERIC DECIMAL",
			"Exact decimal",
			"Exact selectable precision and scale: NUMERIC(precision, scale). Suitable for money and other exact quantities; slower than integer or floating-point arithmetic.",
		},
		{
			"REAL FLOAT4 DOUBLE FLOAT8 FLOAT",
			"Floating point",
			"Approximate binary floating-point numbers. REAL has 6 decimal digits of precision; DOUBLE PRECISION has 15. FLOAT accepts an optional precision.",
		},
		{
			"CHAR CHARACTER VARCHAR TEXT",
			"Character string",
			"TEXT is variable length without a declared limit. VARCHAR(n) limits characters; CHAR(n) is blank-padded. PostgreSQL also accepts CHARACTER VARYING(n).",
		},
		{ "BOOLEAN BOOL", "Boolean", "Stores true, false, or SQL NULL. Standard TRUE and FALSE literals are preferred." },
		{
			"DATE TIME TIMETZ TIMESTAMP TIMESTAMPTZ INTERVAL",
			"Date and time",
			"DATE stores a calendar date; TIME stores a time; TIMESTAMP stores date and time. TIMESTAMPTZ represents an instant and displays it in the session time zone. INTERVAL stores a duration.",
		},
		{ "BYTEA", "Binary string", "Stores arbitrary bytes. Use bytea for binary data, rather than character text." },
		{
			"JSON JSONB",
			"JSON document",
			"JSON stores the input text; JSONB stores a decomposed representation and supports indexing. JSONB discards insignificant whitespace, key order and duplicate keys.",
		},
		{ "UUID", "UUID", "Stores a 128-bit universally unique identifier." },
		{
			"XML INET CIDR MACADDR MACADDR8 BIT VARBIT MONEY",
			"PostgreSQL built-in type",
			"A specialized built-in type. Consult the linked reference for its accepted syntax, range and operators.",
		},
	},
	mysql = {
		{
			"TINYINT SMALLINT MEDIUMINT INT INTEGER BIGINT",
			"Integer",
			"Exact integer type. Storage and range depend on its width and whether UNSIGNED is specified. AUTO_INCREMENT can generate values for an indexed integer column.",
		},
		{
			"DECIMAL DEC NUMERIC FIXED",
			"Exact decimal",
			"Exact fixed-point value. DECIMAL(M,D) specifies total digits and digits after the decimal point; useful for monetary quantities.",
		},
		{
			"FLOAT DOUBLE REAL",
			"Floating point",
			"Approximate floating-point value. Rounding can occur; use DECIMAL when exact decimal arithmetic is needed.",
		},
		{
			"BIT BOOL BOOLEAN",
			"Bit or boolean",
			"BIT(M) stores bit values. BOOL and BOOLEAN are aliases for TINYINT(1); zero is false and nonzero is true.",
		},
		{
			"CHAR VARCHAR TINYTEXT TEXT MEDIUMTEXT LONGTEXT",
			"Character string",
			"Character types use a character set and collation. CHAR is fixed length; VARCHAR is variable length; TEXT types provide larger text storage with size-dependent limits.",
		},
		{
			"BINARY VARBINARY TINYBLOB BLOB MEDIUMBLOB LONGBLOB",
			"Binary string",
			"Stores bytes rather than character strings. BINARY is fixed length; VARBINARY and BLOB types are variable length.",
		},
		{
			"DATE DATETIME TIMESTAMP TIME YEAR",
			"Date and time",
			"DATE stores a date; DATETIME stores date and time; TIMESTAMP is converted between the session time zone and UTC. Fractional seconds precision from 0 to 6 is supported for TIME, DATETIME and TIMESTAMP.",
		},
		{
			"JSON",
			"JSON document",
			"Validates JSON documents and stores them in an optimized internal format. JSON columns can be indexed indirectly using generated columns or supported expression indexes.",
		},
		{
			"ENUM SET",
			"Enumerated string",
			"ENUM selects one declared value; SET represents zero or more declared values. Define the permitted strings in the type declaration.",
		},
		{
			"GEOMETRY POINT LINESTRING POLYGON MULTIPOINT MULTILINESTRING MULTIPOLYGON GEOMETRYCOLLECTION",
			"Spatial type",
			"Stores spatial geometry. Spatial reference systems and spatial indexes have additional requirements; consult the engine documentation.",
		},
	},
}

local references = {
	sqlserver = "https://learn.microsoft.com/en-us/sql/t-sql/data-types/data-types-transact-sql",
	sqlite = "https://www.sqlite.org/datatype3.html",
	postgres = "https://www.postgresql.org/docs/current/datatype.html",
	mysql = "https://dev.mysql.com/doc/refman/8.4/en/data-types.html",
}

function M.items(engine)
	local items = {}
	for _, group in ipairs(catalogs[engine] or {}) do
		for name in group[1]:gmatch("%S+") do
			local note = engine == "sqlite"
					and "\n\nSQLite normally associates storage classes with values, not rigid column types. Affinity is a recommendation, not a restriction. STRICT tables accept only INT, INTEGER, REAL, TEXT, BLOB and ANY."
				or ""
			items[#items + 1] = {
				label = name,
				kind = 25,
				detail = engine .. " | " .. group[2],
				documentation = {
					kind = "markdown",
					value = "# "
						.. name
						.. "\n\n"
						.. group[3]
						.. note
						.. "\n\n[Engine documentation]("
						.. references[engine]
						.. ")",
				},
			}
		end
	end
	return items
end

return M
