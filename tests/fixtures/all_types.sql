SELECT
 toUInt8(255) AS u8, toUInt16(65535) AS u16, toUInt32(4294967295) AS u32, toUInt64(18446744073709551615) AS u64,
 toInt8(-1) AS i8, toInt16(-2) AS i16, toInt32(-3) AS i32, toInt64(-4) AS i64,
 toFloat32(1.5) AS f32, toFloat64(-0.25) AS f64, true AS b,
 'héllo' AS s, toFixedString('ab', 4) AS fs,
 toUUID('00112233-4455-6677-8899-aabbccddeeff') AS id,
 toDate('2024-01-02') AS d, toDate32('1960-01-01') AS d32,
 toDateTime('2024-01-02 03:04:05', 'UTC') AS dt,
 toDateTime64('2024-01-02 03:04:05.678', 3, 'UTC') AS dt64,
 CAST('b' AS Enum8('a' = 1, 'b' = -2)) AS e8, CAST('it\'s' AS Enum16('it\'s' = 1000)) AS e16,
 CAST(NULL AS Nullable(String)) AS n0, CAST('x' AS Nullable(String)) AS n1,
 toLowCardinality('lc') AS lc, CAST('y' AS LowCardinality(Nullable(String))) AS lcn,
 [1, 2, 3]::Array(UInt16) AS arr, [['a'], [], ['b', 'c']]::Array(Array(String)) AS arr2
FORMAT RowBinaryWithNamesAndTypes
