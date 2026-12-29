# Changelog

All notable changes to this project will be documented in this file.

## 0.12.3

- **`LiveViewFormCanBeRehydrated`**: new `:phx_change_optional_in` param lists
  components, such as `".dialog"`, that keep typed text across a reconnect
  themselves, so forms inside them only need an `id`.

## 0.12.2

- **Removed** `Rbtz.CredoChecks.Warning.TargetBlankWithoutNoopener` — current
  browsers already apply `noopener` to links with `target="_blank"`.
- **Removed** `Rbtz.CredoChecks.Warning.NilUnsafeUpdateChange` — it also flagged
  fields that `validate_required/3` had already checked, which can't be `nil`.
- **Removed** `Rbtz.CredoChecks.Warning.TaskAsyncStreamWithoutOnTimeout` — with
  `on_timeout: :kill_task`, callers that ignore results hide timed-out tasks.
- **Removed** `Rbtz.CredoChecks.Warning.UnboundedZlibGunzip` — it also flagged
  data from trusted sources.
- **Removed** `Rbtz.CredoChecks.Readability.PlaceholderTrailingEllipsis`.
- **`RawHtmlElementsInHeex`**: no longer flags tags whose attributes start on
  the next line, as in 0.11.

## 0.12.1

- **Removed** `Rbtz.CredoChecks.Warning.CastProgrammaticForeignKey` — it
  flagged every `*_id` field, most of which are external identifiers or
  references set by application code.

## 0.12.0

- **New check** `Rbtz.CredoChecks.Warning.ExternalUrlInLinkNavigate` — forbids
  passing external `http://` or `https://` URLs to `navigate` or `patch` on
  `<.link>` in HEEx templates; use `href` for external URLs.
- **New check** `Rbtz.CredoChecks.Warning.DstUnsafeDateTimeNewBang` — forbids
  calling `DateTime.new!/3,4` with a time zone other than `"Etc/UTC"` in
  application code, since DST gaps and ambiguous times raise `ArgumentError`.
  Test files are skipped.
- **New check** `Rbtz.CredoChecks.Warning.DoubleEncodeInVerifiedRoute` —
  forbids calling `URI.encode/1,2`, `URI.encode_www_form/1`, or
  `URI.encode_query/1,2` inside Phoenix `~p` verified routes (both in Elixir
  code and HEEx templates), which double-encodes values.
- **New check** `Rbtz.CredoChecks.Warning.TaskAsyncStreamWithoutOnTimeout` —
  requires `on_timeout: :kill_task` on `Task.async_stream`,
  `Task.Supervisor.async_stream`, and `Task.Supervisor.async_stream_nolink` so
  timed-out tasks yield `{:exit, :timeout}` instead of crashing the caller.
- **New check** `Rbtz.CredoChecks.Warning.TargetBlankWithoutNoopener` —
  requires HEEx tags with `target="_blank"` to include `noopener` in their
  `rel` attribute.
- **New check** `Rbtz.CredoChecks.Readability.PlaceholderTrailingEllipsis` —
  forbids trailing `...` or `…` ellipses in HEEx `placeholder` attributes.
- **New check** `Rbtz.CredoChecks.Warning.IncompleteBodyReaderMatch` — forbids
  matching `Plug.Conn.read_body/1,2` directly against `{:ok, _, _} = ...`,
  which crashes on chunked `{:more, partial, conn}` and `{:error, reason}`
  results. Test files are skipped.
- **New check** `Rbtz.CredoChecks.Warning.UnboundedZlibGunzip` — forbids
  `:zlib.gunzip/1` in application code (gzip-bomb risk); use bounded
  `:zlib.safeInflate/2` streaming instead. Test files are skipped.
- **New check** `Rbtz.CredoChecks.Warning.LocalhostInProdCheckOrigin` —
  forbids localhost origins (`http://localhost...`, `127.0.0.1`) in Phoenix
  `check_origin:` configuration inside `:prod` config blocks or
  `config/prod.exs`.
- **New check** `Rbtz.CredoChecks.Warning.CorsicaWildcardWithCredentials` —
  forbids combining `origins: "*"` (or a list containing `"*"`) with
  `allow_credentials: true` in `plug Corsica` or `use Corsica.Router`.
- **New check** `Rbtz.CredoChecks.Warning.CastProgrammaticForeignKey` — forbids
  casting `*_id` foreign-key fields in `Ecto.Changeset.cast/3,4` so callers
  cannot overwrite ownership or parent references from external params
  (`allowed_fields:` exempts user-selectable foreign keys).
- **New check** `Rbtz.CredoChecks.Warning.NilUnsafeUpdateChange` — forbids
  passing `&String.trim/1`, `&String.upcase/1`, `&String.downcase/1`,
  `&String.trim_leading/1`, or `&String.trim_trailing/1` directly to
  `Ecto.Changeset.update_change/3`, which raises `FunctionClauseError` when a
  field is explicitly cleared to `nil`.
- **`RawHtmlElementsInHeex`**: now flags raw HTML tags whose attributes start
  on the next line (`<button\n`, `<input\n`, `<a\n`, …) instead of missing
  multiline openers.
- **Fix**: `PreferSelectorModuleAttributes` no longer crashes the Credo run on
  calls such as `__MODULE__.Page.element(...)`, where the module name starts
  with something other than a plain alias.

## 0.11.0

- **New check** `Rbtz.CredoChecks.Warning.UnhandledAsyncResult` — requires
  every `start_async` with a literal atom name to have a `handle_async/3`
  clause for that name; otherwise the LiveView crashes when the task
  finishes.
- **New check** `Rbtz.CredoChecks.Warning.UnhandledInfoMessage` — requires
  messages a LiveView or GenServer sends itself (`send(self(), ...)`,
  `Process.send_after/3`, `:timer.send_interval/2`, …) to match a
  `handle_info/2` clause, and modules that subscribe to PubSub to define
  `handle_info/2`. An unmatched message crashes a LiveView only when it
  arrives. LiveComponents and helper modules, which run in their caller's
  process, are skipped.
- **New check** `Rbtz.CredoChecks.Warning.UnhandledLiveViewEvent` — requires
  every literal event a LiveView template sends to itself (`phx-click`,
  `phx-submit`, `phx-change`, … and `JS.push`) to have a matching
  `handle_event/3` clause, and in a LiveComponent every event targeted at
  `@myself`. A missing clause compiles and renders, then crashes the
  LiveView when the event fires. Modules with a catch-all `handle_event` or
  an `attach_hook` are skipped.
- **New check** `Rbtz.CredoChecks.Warning.UntrackedTemplateVariable` —
  forbids assigning variables in HEEx templates (`<% total = ... %>`) and
  using `assigns` itself in template expressions. LiveView can't change-track
  either and doesn't warn about them, so they re-render on every change. Only
  LiveView and LiveComponent modules are checked.
- **New check** `Rbtz.CredoChecks.Warning.BlockingCallInLiveView` — forbids
  `Process.sleep`, `:timer.sleep`, `Task.await`, `receive` without `after`
  and `Req` calls (add HTTP clients with `modules:`) in LiveView and
  LiveComponent callbacks. The page can't respond while the callback waits;
  use `start_async/3` or `assign_async/3`.
- **New check** `Rbtz.CredoChecks.Warning.ExpensiveCallInTemplate` — forbids
  `Repo` and `Req` calls in HEEx templates, which run on every render. Add
  context modules with `modules:`.
- **HEEx checks** now also scan a LiveView's colocated template
  (`my_live.html.heex` next to `my_live.ex`), not only `~H` and
  `embed_templates`.
- **New check** `Rbtz.CredoChecks.Warning.LimitWithoutStableOrder` — requires
  Ecto queries with `limit` to `order_by` a unique column (`unique_fields:`,
  default `[:id]`). Without one, the rows returned can change between calls
  and pages repeat or skip rows. Queries built on a variable or function
  call, dynamic orders (`^order`, `fragment`), `limit(1)` with no order,
  `distinct(true)` queries ordered by every field they select, and
  `group_by` queries ordered by every field they group by are skipped.
- **New check** `Rbtz.CredoChecks.Warning.RepoInLoop` — forbids `Repo` calls
  inside `for` comprehensions and `Enum`/`Stream`/`Task.async_stream`
  callbacks, which run one query per item (N+1). Bulk writes
  (`insert_all`/`update_all`/`delete_all`), the query that feeds the loop,
  and loops over a literal list or module attribute are allowed; only `.ex`
  files are checked.
- **New check** `Rbtz.CredoChecks.Warning.RepoAllThenTrim` — forbids
  counting, emptiness checks or picking rows from a `Repo.all` result in
  Elixir (`Enum.count/1`, `length/1`, `Enum.empty?/1`, `hd/1`, `List.first/1`,
  `Enum.take/2`, …). Loading every row to reduce it in memory slows down as
  the table grows; use `Repo.aggregate`, `Repo.exists?` or `limit`. Only `.ex`
  files are checked, and calls with a callback are left alone.
- **New check** `Rbtz.CredoChecks.Warning.QuadraticAccumulation` — forbids
  `acc ++ [item]` on the accumulator of `Enum.reduce/3` and its variants,
  `for ... reduce:`, and recursive functions. Each `++` copies everything
  collected so far, so the loop is quadratic; prepend and `Enum.reverse/1`
  once.
- **New check** `Rbtz.CredoChecks.Warning.EnumAtInLoop` — forbids indexing
  a list by a loop variable with `Enum.at/2`, `Enum.fetch/2` or
  `Enum.fetch!/2` inside `for` or an `Enum`/`Stream` callback. Each call walks
  the list from its head, so the loop is quadratic; walk the lists together
  with `Enum.zip/2` or `Enum.with_index/2`, or index a tuple.
- **New check** `Rbtz.CredoChecks.Warning.UndeclaredExternalResource` —
  requires modules that read files at compile time to declare
  `@external_resource`, and modules that list directories at compile time
  (`Path.wildcard/1`, `File.ls/1`) to define `__mix_recompile__?/0`. Without
  them, editing or adding a file doesn't recompile the module, so stale
  contents ship.
- **New check** `Rbtz.CredoChecks.Warning.StructUpdateBeforeChangeset` —
  forbids updating a struct (`%{s | ...}`, `Map.put/3`, `Map.merge/2`,
  `struct/2`) and then building a changeset from it. The value becomes part of
  the changeset's data rather than a change, so `Repo.update/2` silently
  doesn't write it; use `put_change/3`. One-argument changesets (which take
  attrs) and fresh `struct(Module, ...)` values are not flagged.
- **New check** `Rbtz.CredoChecks.Warning.UnescapedLikeInput` — requires
  values interpolated or concatenated into an Ecto `like`/`ilike` pattern to
  be escaped (`escape_like/1` by default; set `escape_functions:`). Unescaped,
  `%` and `_` in user input act as wildcards, so searching for `%` matches
  every row.
- **New check** `Rbtz.CredoChecks.Warning.SortToPickOne` — forbids sorting
  a list only to take its first or last element (`hd/1`, `List.first/1`,
  `List.last/1`, `Enum.at(_, 0)`, `Enum.take(_, 1)`); use `Enum.min/max` or
  `min_by/max_by`, which take one pass.
- **New check** `Rbtz.CredoChecks.Warning.MembershipInMapKeys` — forbids
  `key in Map.keys(map)` and `Enum.member?(Map.keys(map), key)`, which build
  and scan a list of every key; use `Map.has_key?/2`.
- **New check** `Rbtz.CredoChecks.Warning.AppModuleInMigration` — forbids
  referencing the app's own modules (schemas, contexts) from Ecto migrations.
  A migration runs the app code as deployed, so a later schema or function
  change breaks it on a fresh database or silently changes what it does.
  Modules ending in `MigrationHelpers` are allowed; set `allowed_suffixes:` to
  change that.
- **New check** `Rbtz.CredoChecks.Warning.NotNullColumnWithoutDefault` —
  forbids adding a `null: false` column (or `timestamps()`) without a
  `default:` to an existing table. The migration passes on empty test and dev
  tables and fails in production, where the table has rows.
- **New check** `Rbtz.CredoChecks.Warning.NoCoverallsIgnore` — forbids
  `# coveralls-ignore-*` markers, which keep the coverage number up while the
  code runs untested. Test the code, or delete it if nothing needs it.
- **New check** `Rbtz.CredoChecks.Warning.CredoDisableWithoutCheck` —
  requires `# credo:disable-*` comments to name the check they disable. A bare
  one silences every check there, including issues that arrive later.
- **New check** `Rbtz.CredoChecks.Warning.ObanWorkerWithoutQueue` — requires
  `queue:` on `use Oban.Worker` / `use Oban.Pro.Worker`. Without it jobs go to
  `:default`, and if the app doesn't start that queue they sit `available`
  forever without an error.
- **New check** `Rbtz.CredoChecks.Warning.PipePrecedence` — requires
  parentheses around an operator expression on the left of `|>`
  (`<>`, `++`, `--`, `in`, `not in`, arithmetic): `|>` binds more
  loosely, so `"Hello " <> name |> String.capitalize()` capitalizes the whole
  string. Replaces `Readability.AwkwardPipe`.
- **New check** `Rbtz.CredoChecks.Design.NoSpecs` — forbids `@spec`: without
  Dialyzer nothing checks a spec against its function, so specs drift and
  mislead. `@type`, `@typep`, `@opaque` and `@callback` are allowed.
- **`ClassAttrFormatting`**: dropped the line-length rule and its
  `:max_line_length` param; the check now only requires list syntax for
  multiple interpolated values. `mix format` wraps class lists, and long
  class strings are left to the formatter. Remove any `max_line_length:`
  replacement.
- **`ObanUniqueOptions`** now also requires `keys:` in `unique:` when the
  worker's `perform/1` (`process/1` for Pro workers) reads its args.
  Without `keys:` Oban compares the full args, so an arg added later that
  isn't part of the job's identity lets duplicates through. Workers that
  ignore their args are not flagged.
- **Renamed** `Warning.SortKeywordValidateResult` to
  `Warning.DestructureKeywordValidateAsMap`, and it now requires matching
  `Keyword.validate!/2` results as a map
  (`%{a: a} = opts |> Keyword.validate!(a: 1) |> Map.new()`). Keyword-list
  patterns are flagged whether or not they're sorted first, piped calls are
  checked too, and binding the result to a variable is no longer flagged.
- **Renamed** `Readability.AtomHttpStatusCodes` to
  `Readability.HttpStatusCodeStyle`, and it now requires **integer** status
  codes in test files (`json_response(conn, 200)`, `assert_error_sent 404, ...`,
  `send_resp(conn, 500, "")` in test stubs), matching Phoenix's generated
  tests. Application code still uses atoms. `assert_error_sent/2` is now
  checked too.
- **Removed checks** — style rules that don't change behaviour and that agents
  and the formatter don't naturally follow, so they cost fix-up churn without
  catching bugs: `Readability.AwkwardPipe` (replaced by
  `Warning.PipePrecedence`), `Readability.PreferModuleAttributeForPageMetadata`,
  `Readability.PreferBlockFormForMultilineIf`,
  `Readability.ShorthandDefMustBeCompact`, `Readability.PreferCapture`,
  `Refactor.RedundantThen`, `Refactor.PreferWithOverCase`,
  `Readability.PreferNilEquality`, `Readability.PreferSigilSForEscapedQuotes`,
  `Readability.SnakeCaseVariableNumbering`, `Readability.NoModuledocFalse`,
  `Readability.FunctionSpacing`, `Readability.MimicCallStyle`,
  `Readability.RedundantClassAttrWrapping`,
  `Readability.PreferBooleanDataAttrShorthand` and
  `Refactor.PreferForAttrOverForBlock`. Drop any `all_replacing/1` entries
  that name them.

## 0.10.1

- **`OneModulePerFile`**: a struct-only or exception module that comes first in
  a file no longer makes the module after it count as an extra module.
- **`PreferSelectorModuleAttributes`**: new `:extra_functions` param adds
  project helpers to the default `:functions` instead of replacing them; sigil
  selectors without interpolation (`~s(a[href="/"])`) are now flagged; custom
  element tag names (`"amp-img"`) are allowed like other bare tag names.
- **`PreferVerifiedRoutes`**: no longer flags paths with escape sequences
  (`"/a\n"`) — `~p` doesn't unescape them, so the suggested `~p` would request
  a different path.

## 0.10.0

- **Performance**: checks reuse Credo's cached AST and skip files they can't
  apply to, roughly halving run time.
- **New check** `Rbtz.CredoChecks.Readability.MimicCallStyle` — enforces the
  call style Mimic's docs use in test files: flags unpiped
  `expect(Module, :fun, ...)` / `stub(Module, :fun, ...)` (pipe the module in
  instead) and `reject(:fun, arity)` / `reject(Module, :fun, arity)` (use
  `reject(&Module.fun/arity)`), including `Mimic.`-qualified calls.
  `stub(Module)` is left alone. Only runs when the project depends on
  `:mimic`; set `detect_dependency: false` to always run.
- **New check** `Rbtz.CredoChecks.Readability.ReqTestCallStyle` — enforces the
  call style Req's docs use in test files: flags `Name |> Req.Test.expect(...)`
  / `Name |> Req.Test.stub(...)` in favour of passing the name as the first
  argument.
- **New check** `Rbtz.CredoChecks.Readability.PreferDateTimeShift` — prefers
  `DateTime.shift/2` (and the `NaiveDateTime` / `Date` / `Time` equivalents)
  over `add` for calendar arithmetic: flags a `:minute` / `:hour` / `:day` /
  `:week` unit, second offsets whose integer literals multiply to whole
  minutes, and every `Date.add/2`, naming the equivalent `shift` option.
- **New check** `Rbtz.CredoChecks.Design.OneModulePerFile` — requires one
  module per file under `lib/`, flagging nested and sibling modules. Exception
  modules and struct-only modules may stay with their owner; modules generated
  inside `quote` are ignored.
- **New check** `Rbtz.CredoChecks.Warning.ApplicationPutEnvInTests` — forbids
  `Application.put_env` / `Application.put_all_env` in test files (application
  env is global, so the test can't run async); `test_helper.exs` is exempt.
- **New check** `Rbtz.CredoChecks.Readability.NoModuledocFalse` — forbids
  `@moduledoc false`: write a `@moduledoc` or leave the attribute out (pair
  with Credo's `Readability.ModuleDoc` check disabled).
- **New check** `Rbtz.CredoChecks.Warning.ObanUniqueOptions` — requires an
  Oban worker with a literal `unique:` (or `unique: true`) to state `period:`
  (Oban's default dedupes for only 60 seconds), and to pair `period: :infinity`
  with `states: :incomplete` (the default states block re-enqueueing once a job
  completes).
- **New check** `Rbtz.CredoChecks.Warning.UnmatchedRepoUpdateAll` — requires
  pattern-matching `Repo.update_all` results under `lib/`, flagging a dropped
  statement or a match against `_` / `_name`, since an update that matches no
  rows is otherwise silent.
- **New check** `Rbtz.CredoChecks.Readability.PreferVerifiedRoutes` — requires
  `~p` for in-app paths in navigation calls, HEEx `navigate=` / `patch=`
  attributes, and test requests / redirect assertions (including
  `redirected_to(conn) == "/..."`); `ignore_tags:` exempts
  tagged tests (e.g. requests to a different host).
- **New check**
  `Rbtz.CredoChecks.Readability.PreferModuleAttributeForPageMetadata` —
  requires static `page_title` / `page_description` (configurable via `:keys`)
  to be declared as module attributes, flagging string literals passed to
  `assign` / `render`.
- **New check** `Rbtz.CredoChecks.Readability.PreferSelectorModuleAttributes`
  — requires test selectors to be declared as module attributes, flagging
  string-literal selectors passed to selector-taking functions (`:functions`)
  and selector builders like `by_test_id` (`:selector_builders`) in test
  files; bare tag names are allowed.

## 0.9.0

- **New check** `Rbtz.CredoChecks.Readability.FunctionSpacing` — requires
  consistent blank-line spacing around function definitions. Header blocks
  (`@doc`, `@impl`, `@spec`, `@dialyzer`, `@deprecated`, `@since`, `@decorate`
  / `@decorate_all`, plus full-line comments attached above/below those attrs)
  must be preceded by a blank line (unless the line above is the `defmodule` /
  `defprotocol` / `defimpl` opener) and sit flush against the first clause —
  never a blank line under the header. Header attributes may stack without
  blanks between them. Multi-clause functions (same name + arity; `def` /
  `defp` / `defmacro` / `defmacrop`) are compact when every clause is
  single-line, and separated (blank lines between clauses) when any clause is
  multi-line.

## 0.8.0

- **New check** `Rbtz.CredoChecks.Refactor.PreferWithOverCase` — flags a
  two-clause `case` whose only non-happy-path clause re-returns an error shape
  unchanged: an `{:error, ...}` tuple or the bare `:error` atom (e.g.
  `{:error, reason} -> {:error, reason}`). A `with` expresses this more
  directly, since its implicit `else` passes the non-matching value through.
  Non-error pass-through clauses (`nil -> nil`, `other -> other`), guarded
  clauses, a catch-all happy path paired with the error pass-through,
  identity cases, and `case`s with one or three-plus clauses are left alone.

## 0.7.1

- **`AtomHttpStatusCodes`**: now also flags integer status codes passed to the
  `Phoenix.ConnTest` assertion helpers `response/2`, `json_response/2`,
  `html_response/2`, and `redirected_to/2` (e.g. `json_response(conn, 200)` →
  `json_response(conn, :ok)`).

## 0.7.0

- **New** `Rbtz.CredoChecks.all/0` — returns every check in this library as a
  `{module, opts}` tuple, ready to append to the `enabled:` list in `.credo.exs`.
  The list is auto-discovered, so it stays in sync as checks are added. This is now
  the recommended way to enable the checks (see the README).
- **New** `Rbtz.CredoChecks.all_replacing/1` — like `all/0`, but takes `{module, opts}`
  replacements to customise a check's options, or `{module, false}` to disable it; an
  unknown module raises `ArgumentError`.

## 0.6.0

- **New check** `Rbtz.CredoChecks.Readability.ModuleAttrCollectionFormatting` —
  flags multi-line collections assigned to module attributes (word sigils,
  lists, maps/structs, and tuples) that put more than one item on a line. Each
  item should sit on its own line so the collection is easy to scan, diff, and
  update. Single-line collections are unaffected, however many items they hold.

## 0.5.0

- **New check** `Rbtz.CredoChecks.Readability.PreferBlockFormForMultilineIf` —
  forbids the keyword form `if cond, do: x, else: y` (and the `unless`
  equivalent) when the expression spans more than one line. Switch to the
  `do ... else ... end` block form. Single-line keyword form and block form
  are unaffected.

## 0.4.0

- **New check** `Rbtz.CredoChecks.Readability.PreferNilEquality` — prefers
  `x == nil` / `x != nil` over `is_nil(x)` / `not is_nil(x)` / `!is_nil(x)` in
  `if` / `unless` / `cond` / `case` conditions and `assert` / `refute`
  arguments. Walks through `and` / `or` / `&&` / `||` / `not` / `!`. Guards
  (`when ...`) and Ecto query DSL are unaffected.

## 0.3.0

- **`AwkwardPipe`**: new sub-rule (Rule 10) flags single-step pipes wrapped in
  parentheses just to dot-access their result — e.g. `(x |> URI.parse()).host`
  should be `URI.parse(x).host`.

## 0.2.0

- **New check** `Rbtz.CredoChecks.Readability.RedundantClassAttrWrapping` — flags HEEx
  `class={...}` attributes whose wrapping is unnecessary (`class={"foo"}` /
  `class={["foo"]}` → `class="foo"`; `class={[expr]}` → `class={expr}`).
- **`ClassAttrFormatting`**: the max-line-length rule now scans every source line a
  `class={...}` / `class="..."` attribute spans, not just the opening line. Long
  string literals buried inside a multi-line list are now flagged, and the issue is
  reported on the offending inner line.
- **Fix**: `HeexSource` now reports line numbers correctly for `~H""" ... """`
  heredoc sigils. Previously every issue was off by one because the AST's
  `line:` metadata points at the opening `~H"""` while content starts on the
  next line. Affects every HEEx-scanning check.

## 0.1.0

Initial release — 39 Credo checks (6 Design, 11 Readability, 6 Refactor, 16 Warning)
extracted from internal Tiny Robots use. See the [README](README.md) for the full list.
