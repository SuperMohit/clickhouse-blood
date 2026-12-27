# ClickHouse for Blood: architecture

A ClickHouse client library for Blood, and later a terminal database browser built on it.

Status: the type parser, RowBinary codec, `@derive(clickhouse.Row)`, `@derive(clickhouse.InsertRow)`, enum columns, HTTP queries, buffered and streamed, and batched inserts exist. Everything else here is design.
See [README.md](README.md) for how to use it, and [LIMITS.md](LIMITS.md) for what is missing.

## Goals

- Typed queries: rows decode into Blood structs, and a type mismatch is an error, never a silent conversion.
- Fast by default: no allocation per row unless the caller asks for owned data.
- Testable without a server: all parsing and encoding is pure.

Blood is pre-alpha, and its TLS and cryptography are unaudited. Treat this library as experimental,
and use it over plain HTTP to a local or trusted server.

## Layers

```text
browser app (tui)                                        started
   └─ Source interface ─┬─ ClickHouse adapter
                        └─ SQLite / Postgres adapters (via sql)

clickhouse.http   sends requests, streams replies        started, network access
clickhouse        types, encoding, parameters            started, no I/O (caps: [])
```

A native TCP transport could be added later as `clickhouse.tcp`. It would reuse the type parser and value types.

```text
workspace.blood          pins Blood 0.0.25
pkg/clickhouse/          pure core
pkg/clickhouse/wire/     RowBinary readers and writers
pkg/clickhouse/http/     queries over HTTP, buffered and streamed
tests/live/              checks against a real server
apps/browser/            terminal browser
tests/fixtures/          bytes captured from a real server
```

## Decisions

| Area | Decision | Reason |
|---|---|---|
| Interface | Our own, not Blood's `sql` package | `sql.Val` stops at `i64`, so large `UInt64` values don't fit. `sql.Db` requires transactions, and its list of dialects is fixed |
| Protocol | HTTP | Documented and stable |
| Format | `RowBinaryWithNamesAndTypes` | Column names and types are checked before any row is decoded |
| Parameters | Sent separately (`{min:UInt64}` with `param_min=5`) | Prevents SQL injection |
| Compression | zstd, through `http.Client.Decompress` | Already in Blood 0.0.25 and it streams. ClickHouse's own LZ4 blocks need CityHash128, so add them only if measurements justify it |
| Inserts | One request per batch, limited by rows and bytes | Blood's HTTP client only sends complete bodies |
| Column types for inserts | Read with `DESCRIBE TABLE`, and sent back in the header | The server refuses a header whose types are not exactly the table's, down to `LowCardinality` |
| Insert SQL | In the address, with only data in the body | The server skips spaces and newlines after SQL, and the data can start with a byte that looks like one |
| Failed inserts | The batch is kept, and the caller decides whether to send the same bytes again | A failed or lost batch may have been stored, at least in part. A token lets the table ignore a repeat, if it keeps tokens |
| Retries (planned) | Reads automatically. Inserts only with a deduplication token | A blind retry can duplicate rows, and the table must support deduplication |
| Errors | Server, transport, decode and usage errors are separate | Callers handle them differently. Server errors keep ClickHouse's code and message |

## Reading results

Three ways to read, because they cost very different amounts:

| API (planned) | Rows are | Use for |
|---|---|---|
| `fetch_all<T>()` | Owned structs | Everyday queries |
| `for_each` | Lent, not copied | Large scans |
| Column batches | One buffer per column | The browser, and queries whose columns aren't known in advance |

Decoding 1 million rows of `u64`, string, `i64` on an Apple M3 Pro with Blood 0.0.25 (one thread, best of 9,
repeated synthetic data in memory):

| Design | 13-byte strings | Allocations | 43-byte strings | Allocations |
|---|---|---|---|---|
| Lent rows | 1.6 ms | 0 | 1.8 ms | 0 |
| Columns | 6.2 ms | 4 | 8.9 ms | 4 |
| Structs | 5.9 ms | 1 | 27.8 ms | 1 million |
| A list of values per row | 90.7 ms | 1 million | 112.6 ms | 2 million |

These came from a prototype, not this library. Use them to compare designs, not to predict query speed.
Don't build an API around a list of values per row.

Rules for hot paths:

- Match columns to struct fields once per query, never per row.
- Keep one decode buffer per stream, and carry over only the incomplete row between chunks.
- Use `http.Client.open` and `read_body` for large results. `Client.execute` buffers the whole reply, 8 MiB by default.
- Guard allocation-free paths with `@budget(max_heap_allocs: 0)` in tests.

## Errors after `200 OK`

A query can fail after its reply has started with `200 OK` and some rows. A simple decoder would read the error as
rows, and with fixed-width columns could even end cleanly and report nothing.

| Server | What it sends after the rows |
|---|---|
| 24.10.2.80 | `Code: 395. DB::Exception: ...`, then a normal end |
| 26.12.9.19 | `\r\n__exception__\r\n<tag>\r\n<message>...`, then a broken connection. The random tag was announced in the `X-ClickHouse-Exception-Tag` header |

- **Buffered queries** (`fetch_*`, `execute`) send `wait_end_of_query=1`, which turns the failure into an error status.
- **Streams** (`for_each`, `open_stream`) check for the error wherever a row would start, before decoding it. About 20
  failing queries on each version, with different causes, column types, block sizes and thread counts, all put it
  exactly there. Data containing such text has it inside a row, so it does not match, and nothing has to be held back.
- A connection that breaks without an error is a failure too, never the end of the rows.

## Types

- **Now:** integers to 64 bits, `Float32/64`, `Bool`, `String`, `FixedString`, `UUID`, `Date`, `Date32`, `DateTime`,
  `DateTime64`, `Enum8/16`, `Nullable`, `LowCardinality`, `Array`, `Decimal`, `Map`, `Tuple`, `IPv4/IPv6`, 128 and
  256-bit integers, `JSON`, `Variant`, `Dynamic`. `Nothing` parses, because `NULL` alone has type
  `Nullable(Nothing)`.

An unsupported type fails with `Error.UnsupportedType` naming it. `String` columns can hold bytes that aren't
UTF-8: `read_str` refuses them and `read_bytes` lends them unchanged.

Known limits, and which of them wait on Blood: [LIMITS.md](LIMITS.md).

## Testing

1. Bytes captured from a real server, random round trips, and replies cut at every byte.
2. A stub HTTP server (`http.Client.Stub`) for errors, cut-off replies and timeouts.
3. A ClickHouse container in Docker.

## Browser

Today: a query box and its results. Planned: a list of tables, results a page at a time, then SQLite and Postgres
through `sql`.

- `state.blood` holds what is on the screen and `screen.blood` draws it. Neither touches the terminal or the network, so
  tests drive them directly.
- `worker.blood` runs one query at a time in its own task, and sends messages that wake the screen. Each query races
  against a cancel signal, and losing closes its connection. Messages carry the query's number, so late ones are ignored.
- **Closing the connection is not enough to stop a query.** The server went on working until
  `cancel_http_readonly_queries_on_client_close` was set, which only applies to read-only queries.
- `readonly=2` makes the server refuse writes, whatever the SQL says.
