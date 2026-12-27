SELECT
 toDate('2149-06-06') AS d, toDate32('2299-12-31') AS d32,
 toDateTime('2106-02-07 06:28:15', 'Asia/Kolkata') AS dt,
 toDateTime64('1900-01-01 00:00:00.001', 3, 'UTC') AS ms,
 toDateTime64('1969-12-31 23:59:59.999999', 6, 'UTC') AS us,
 toDateTime64('2262-04-11 23:47:16.854775807', 9, 'UTC') AS ns,
 toDateTime64('2299-12-31 23:59:59.999', 3, 'UTC') AS far,
 [toDateTime64('2024-01-02 03:04:05.678', 3, 'UTC')] AS list, CAST(NULL AS Nullable(Date)) AS none
FORMAT RowBinaryWithNamesAndTypes
