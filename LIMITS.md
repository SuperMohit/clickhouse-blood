# Limits to revisit

Things this library cannot do yet, why, and what would let us fix them. Add a row when you hit a new limit, and
delete the row when it is lifted.

Check this list each time the Blood version in `workspace.blood` changes. Last checked on 27 December 2026 with 0.0.25.

## Waiting on Blood

| Limit today | What Blood lacks | How to tell it has arrived | Then change |
|---|---|---|---|
| `to_timestamp` gives `.None` outside the years 1677 to 2262, but ClickHouse reaches 2299 | A `std.time.Timestamp` wider than `i64` nanoseconds | `blood show std.time.Timestamp` no longer shows `ns: i64` | Return a plain timestamp from `DateTimeMillis`, `DateTimeMicros` and `DateTime64`. The row itself already holds the full value |

## Our choice, possible now

| Limit today | How to lift it |
|---|---|
| Rows do not keep a column's timezone. The instant is right, and the name is still in `Header` | Blood's `time` package loads timezones, but needs file access, so convert outside this package (`caps: []`) |
| `Time`, `BFloat16`, `Interval*`, geo types, `AggregateFunction` and `Tuple()` make the whole query fail, even in a column no field wants | Teach `Type.parse` and `skip_value` each one. A type we cannot parse cannot be skipped, because its length is unknown. Until then, list the columns you need instead of `SELECT *` |
| An enum with a name that the Blood enum lacks makes the whole query fail, so adding a value in ClickHouse breaks older programs | Read the column as `Value`, or `toString(column)` as `str`. A catch-all variant could be added to `enum_derive.blood` |
| A `Dynamic` or `JSON` value holding a type we cannot read fails its row, not just the query's start, because values carry their own types | Teach `read_type` in `wire/dynamic.blood` the type |
| `Json` gives paths and values, not the original text | Select `toString(column)` into a `str`. Rebuilding the text here could differ from the server's, because dates inside JSON follow the server's timezone |
| `Tuple` fields hold 2 to 4 elements | Add an impl for each longer tuple in `column.blood` and `to_column.blood` |
| `Value` and `Json` fields cannot be inserted, so neither can `JSON`, `Variant` and `Dynamic` columns | Give both a `ToColumn`, which has to write each value's own type for `Dynamic` and `JSON` |
| An insert batch is built in memory, and is not compressed | Blood's HTTP client only sends complete bodies. For compression, a zstd body with `Content-Encoding: zstd` |
| A streamed query's error is found only where a row would start. ClickHouse 24.10 and 26.12 always put it there. If a server without `X-ClickHouse-Exception-Tag` ever wrote it inside a row, it would show up as a decode error, or could be read as part of a string | Nothing to do unless a server is seen doing it. Newer servers also break the connection, so they are safe either way |
| Replies are not compressed | `enable_http_compression=1` with `http.Client.Decompress`. 24.10 sent an unreadable zstd reply for a failed query in one test, so check errors first |
| Streamed rows are owned structs, so long strings allocate | Lent rows, which need a second kind of `FromColumn` |
| The browser shows only the first 1,000 rows, and an error above the rows can push the selected one off the screen | Load a page at a time, and count the error's lines in `screen.blood` |
| Browsing very long rows takes much server memory, because ClickHouse builds blocks of about 65,000 rows | Set `max_block_size` in the SQL. Setting it for every query would slow down large scans |
| No automatic retries over HTTP | The client cannot tell a read from a write in SQL text, so the caller has to say which it is |
