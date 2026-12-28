local M = {}

local catalogs = {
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
