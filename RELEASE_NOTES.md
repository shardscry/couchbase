# CouchBase 0.0.6

KV clients, pools, clusters, and scoped collections now support atomic
conditional writes.

- `insert(key, value)` creates a document and returns `false` if the key exists.
- `get_with_cas(key)` returns the bytes and CAS token together, or `nil` if absent.
- `replace(key, value, cas)` returns `false` if another writer changed or
  deleted the document. A zero token raises `ArgumentError`.

Both writes accept expiry and typed JSON. Pass `json: true` for pre-encoded
JSON. On a lost response, the cluster raises a transport error and leaves
the caller to check the document before retrying. Existing `get`, `set`,
and `delete` behavior is unchanged.

[Conditional write examples](https://github.com/shardscry/couchbase/blob/v0.0.6/docs/4.MANUAL_key-value-service.md#atomic-conditional-writes)

## Connections and transport

- Connection strings support `couchbase://`, `couchbases://`, and HTTP(S)
  Management URLs, multiple seed hosts, per-host ports, credentials, bucket
  paths, and TLS/network options.
- Service and endpoint types expose plaintext and TLS ports. The cluster-level
  `Client` enumerates service endpoints and probes TCP reachability.
- Shared TCP, TLS, and HTTP helpers provide connect/read/write timeouts,
  certificate verification, hostname overrides, and custom OpenSSL contexts.

## Key Value service

- Binary protocol negotiation, SASL PLAIN authentication, and bucket selection
  over plaintext or TLS sockets.
- Document `get`, `set`, and `delete`; expiration through `touch` and atomic
  get-and-touch; `increment` and `decrement` counters.
- Typed JSON storage and `get_as` for `JSON::Serializable` models.
- Fixed-size `KV::Pool` with connection checkout and pooled operation helpers;
  `KV::Cluster` provides seed failover through one active pool.
- Named scope and collection contexts, collection manifest lookup, and
  collection-aware key encoding. Clients, pools, and clusters support global
  bucket/scope/collection defaults and chainable collection helpers.
- Management bucket-config discovery selects the bucket's `numVBuckets`,
  fixing `NotMyVbucket` errors for buckets with counts such as 64. Explicit
  vbucket counts and discovery opt-out are supported; unavailable config falls
  back to 1024 vbuckets.

## Query service

- Authenticated N1QL/SQL++ over HTTP/HTTPS with positional and named parameters,
  readonly requests, scan consistency, rows, metadata, warnings, and errors.
- SQL++ statements support reads and mutations such as `INSERT`, `UPSERT`,
  `UPDATE`, and `DELETE`.
- Query-node discovery from Management topology, alternate network selection,
  explicit topology refresh, static seed fallback, and endpoint failover.
- Explicit prepare/execute APIs, `adhoc: false` plan caching, and one reprepare
  attempt when a cached plan is missing. Cache keys include query context.
- Reusable HTTP connections and endpoint clients across repeated requests.
- Named bucket/scope/namespace context arguments, chainable bucket/scope
  helpers, connection-level defaults, and bucket paths in connection strings.
- Typed `query_as`, row iteration, streamed `query_each`/`query_each_as`, and
  single-use `Query::Cursor` with typed row consumption.
- Per-query `RetryPolicy` values and a `no_retry` default. The policy API is
  available; automatic retry/backoff execution remains future work.

## Examples, tests, and documentation

- Eleven standalone example applications each provide their own manifest,
  lockfile, README, and local types. They use the published CouchBase shard
  without shared example code and can be copied outside this repository.
- The Kemal HTTP API implements UUID-keyed user CRUD at `/users`, JSON input
  validation, SQL++ pagination with named LIMIT/OFFSET parameters, a separate
  count query, and `RequestPlus` consistency for completed KV writes.
- The API separates routing, handlers, pure user entities, request structs,
  configuration, and repositories implementing `CouchbaseStore(T)`. Athena
  wires dependencies through one application container; each concrete handler
  declares `inject user_repository` and includes HTTP helpers from a `Base`
  module. In-memory tests replace the repository binding without opening real
  database connections.
- Local Docker Compose initializes Couchbase; repeatable SQL++ index setup and
  documented environment variables support local development.
- HTTP specs run with both an in-memory repository and real Couchbase, covering
  CRUD, UUID keys, validation, pagination boundaries, ordering, and totals.
  Database specs also verify physical UUID keys, SQL++ visibility after KV
  changes, and exclusion of unrelated documents.
- Ten CLI examples cover endpoint probes, KV operations and pooling, seed
  failover, expiration, Query basics, prepared statements, cursors, mutations,
  and retry policy arguments. Each example owns its configuration and models,
  seeds its own data when needed, and cleans up its document keys.
- Unit specs and real Couchbase integration specs are migrated to `CouchBase`.
  Query fixtures live under `spec/helpers`, independent of runnable examples.
  CI retains Community 7.6/8.0 integration jobs, Enterprise 7.6/8.0 Query TLS
  jobs, and Community Query TLS coverage through an nginx proxy. It also builds
  each standalone example and runs the HTTP specs, real database API specs,
  and CLI examples.
- Installation, quick-start, KV, Query, and glossary manuals accompany
  generated API documentation. Formatting, Ameba, coverage tooling, and local
  commit hooks are retained.
- Ameba 1.7 supports dependency installation with Crystal 1.21.
- Coverage CI uses Ubuntu 24.04 with a cached kcov 43 source build for
  compatibility with the current Crystal toolchain.
- Tag-driven publishing checks manifest and source versions and updates an
  existing release when the same version tag is replaced.

## Migration

Use the `couchbase` dependency from `shardscry/couchbase`. Replace
`require "crybase"` with `require "couchbase"` and `CryBase::CouchBase` with
`CouchBase`. Shared namespaces become `CouchBase::Connectivity` and
`CouchBase::Interfaces`.

## Current limits

KV clusters provide seed failover rather than node/vbucket-map routing. Query
connection pooling, general automatic retry/reconnect execution, durability,
and observe are not implemented. Search, Analytics, Index,
Eventing, Views, and full Management protocol clients are not implemented.
`CouchBase::Client#connect` probes TCP only; use service-specific clients for
authenticated protocol operations.
