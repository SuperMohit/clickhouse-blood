# ClickHouse for Blood

A [ClickHouse](https://clickhouse.com) client for the [Blood](https://blood-lang.org) language. It works over HTTP, and
reads and inserts rows as plain structs.

- **Checked types.** Columns are matched to fields by name, and each query checks their types before reading any row.
  Nothing is converted silently.
- **Streaming.** Read results of any size in constant memory. A query that fails partway is an error, never a short result.
- **Batched inserts.** A failed batch is kept, so you can send exactly the same rows again.
- **Safe parameters.** Values travel apart from the SQL.

> Blood is pre-alpha, and so is this library. Tested with Blood 0.0.25 against ClickHouse 24.10 and 26.12, on an Apple
> Silicon Mac.

## Example

```blood
namespace app

@derive(clickhouse.FromColumn, clickhouse.ToColumn, Copy, Eq, Show)
enum Status { Active, @clickhouse.FromColumn(name: "on-hold") OnHold }

@derive(clickhouse.Row, clickhouse.InsertRow, Show)
struct User { id: u64, name: str, status: Status }

fn run() needs { http.Client, std.sys.Stdio } fails { clickhouse.http.Error, std.sys.IoError } {
    let c = clickhouse.http.Config { url: "http://127.0.0.1:18123", password: "probe" }
    clickhouse.http.execute(c, clickhouse.http.Query.new("CREATE OR REPLACE TABLE users (id UInt64, name String, status Enum8('Active' = 1, 'on-hold' = 2)) ENGINE = MergeTree ORDER BY id"))?
    let users = [User { id: 1, name: "ann", status: Status.Active }, User { id: 2, name: "bo", status: Status.OnHold }]
    let _ = clickhouse.http.insert<User>(c, "users", users)?

    let q = clickhouse.http.Query.new("SELECT * FROM users WHERE id >= {min:UInt64}").with_param("min", "2")
    for user in clickhouse.http.fetch_all<User>(c, q)? { std.sys.Stdio.write_out("$user\n")? }
}

pub fn main() fails { clickhouse.http.Error, std.sys.IoError } {
    let config = http.ClientReactorConfig { allow_http: true, allow_private_ips: true }
    provide { std.sys.Host, std.tasks.PoolTasks, http.DnsLookup, http.Client.Reactor(config) } { run()? }
}
```

This prints `User { id: 2, name: bo, status: Status.OnHold }`.

`allow_http` and `allow_private_ips` are for a local server. The password is sent as a header, so use HTTPS for any other.

## Install

Blood asks you to approve the access each package gets, so list it in `package.blood`, then run
`blood pkg lock`.

```blood
Package {
    name: "app"
    entry: "app.main"
    toolchain: "0.0.25"
    deps: [
        Dep { name: "clickhouse", source: .Git { url: "https://github.com/SuperMohit/clickhouse-blood.git", tag: "v0.1.0", path: "pkg/clickhouse" }, caps: [] }
        Dep { name: "clickhouse.http", source: .Git { url: "https://github.com/SuperMohit/clickhouse-blood.git", tag: "v0.1.0", path: "pkg/clickhouse/http" }, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
        Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
    ]
    grants: [
        Grant { via: ["http", "schedule"], caps: [.Clock] }
        Grant { via: ["http", "tls"], caps: [.Fs] }
        Grant { via: ["http", "tls.io"], caps: [.Fs, .Net] }
    ]
}
```

`clickhouse.AnyRow`, `RowStream.columns` and the browser are newer than v0.1.0.

## What to call

| To | Use |
|---|---|
| Read a result that fits in memory | `fetch_all`, `fetch_one`, `fetch_optional` |
| Read a result of any size | `for_each`, `open_stream` |
| Read columns you do not know in advance | `clickhouse.AnyRow` as the row type, and `RowStream.columns` |
| Insert rows you already have | `insert` |
| Insert more rows than fit in memory | `open_inserter` |
| Run a statement that returns no rows | `execute` |

All are in `clickhouse.http`. `blood map 'clickhouse.*' --docs` lists everything.

## Field types

| ClickHouse | Blood |
|---|---|
| `UInt8` to `UInt64`, `Int8` to `Int64`, `Float32/64`, `Bool` | `u8` to `u64`, `i8` to `i64`, `f32`, `f64`, `bool` |
| `Int128/256`, `UInt128/256`, `Decimal`, `UUID` | `clickhouse.Int128` and so on, `clickhouse.Decimal`, `clickhouse.Uuid` |
| `String` | `str`, or `std.bytes.Bytes` when it may not be UTF-8 |
| `FixedString` | `std.bytes.Bytes` |
| `Date`, `Date32`, `DateTime` | `clickhouse.Date`, `clickhouse.Date32`, `clickhouse.DateTime` |
| `DateTime64` | `clickhouse.DateTimeMillis`, `DateTimeMicros` or `DateTimeNanos` for precision 3, 6 or 9, or `DateTime64` for any |
| `Enum8`, `Enum16` | An enum that derives `clickhouse.FromColumn` and `clickhouse.ToColumn` |
| `IPv4`, `IPv6` | `std.sys.Ipv4Addr`, `std.sys.Ipv6Addr` |
| `Nullable(T)`, `Array(T)`, `Tuple` of 2 to 4 | `Option<T>`, `Vec<T>`, `(A, B)` |
| `Map(K, V)` | `Vec<(K, V)>` |
| `JSON`, `Variant`, `Dynamic` | `clickhouse.Json`, `clickhouse.Value`. Read only |

`LowCardinality(T)` is the same as `T`. [LIMITS.md](LIMITS.md) lists what is missing.

## Browser

A first version of a terminal browser: type a query, and move through up to 1,000 rows of its result. It only reads,
keeps responding while a query runs, and Escape stops the query on the server too.

```sh
CLICKHOUSE_URL=http://127.0.0.1:8123 CLICKHOUSE_PASSWORD=... blood run browser.main
```

`CLICKHOUSE_USER` and `CLICKHOUSE_DATABASE` work as well.

## Development

`blood check` and `blood test` need no server. To check against a real one, which creates and drops tables:

```sh
docker run -d --rm --name chblood-probe -e CLICKHOUSE_USER=default -e CLICKHOUSE_PASSWORD=probe \
  -p 127.0.0.1:18123:8123 clickhouse/clickhouse-server:24-alpine
blood run live.main    # set LIVE_URL for a server at another address
docker stop chblood-probe
```

If a built program won't start on macOS, set `MACOSX_DEPLOYMENT_TARGET=14.4`.

Each `.sql` file in `tests/fixtures` made the `.rowbinary` file beside it, whose bytes are also in a `_tests.blood` file:

```sh
docker run --rm -i --entrypoint clickhouse clickhouse/clickhouse-server:24-alpine local --multiquery \
  < tests/fixtures/wide.sql > tests/fixtures/wide.rowbinary
```

[ARCHITECTURE.md](ARCHITECTURE.md) explains the design.

## Licence

[MIT](LICENSE)
