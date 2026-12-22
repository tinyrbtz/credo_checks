# Tiny Robots Credo Checks

[![CI](https://github.com/tinyrbtz/credo_checks/actions/workflows/ci.yml/badge.svg)](https://github.com/tinyrbtz/credo_checks/actions/workflows/ci.yml)
[![Hex version](https://img.shields.io/hexpm/v/rbtz_credo_checks.svg "Hex version")](https://hex.pm/packages/rbtz_credo_checks)
[![Hex downloads](https://img.shields.io/hexpm/dt/rbtz_credo_checks.svg "Hex downloads")](https://hex.pm/packages/rbtz_credo_checks)
[![License](http://img.shields.io/:license-mit-blue.svg)](http://doge.mit-license.org)

**Highly opinionated** [Credo](https://hexdocs.pm/credo/) checks used by [Tiny Robots](https://github.com/tinyrbtz). They encode the Elixir / Phoenix / LiveView conventions we rely on across our apps.

These checks are **opinionated by design** — they enforce the Tiny Robots house style and may not be suitable (or desired) for contribution upstream to mainline Credo. They're published here so our projects can share them, but anyone sharing our conventions is welcome to use them.

## Available checks

See the individual modules for full descriptions and examples. The recommended way to enable
them is `Rbtz.CredoChecks.all/0` — see [Installation and configuration](#installation-and-configuration).

### Design

- `Rbtz.CredoChecks.Design.BareScriptInHeex`: Forbids raw `<script>` tags in HEEx templates — use a `phx-hook`, the root layout, or import through the asset bundler.
- `Rbtz.CredoChecks.Design.CnInClassList`: Enforces correct use of the `cn(...)` class-merging helper in HEEx `class={...}` attributes — flags `cn([...])` with no `@assign` (wasted), bare lists mixing literal classes with any caller-provided assign (unwrapped, so TwMerge can't dedupe), and `cn(...)` calls where assigns aren't listed last (TwMerge keeps the last value, so assigns before literals lose their override). Configurable via `:helper_name` (default `"cn"`).
- `Rbtz.CredoChecks.Design.CustomAliasInRouterScope`: Forbids manual `alias` statements inside Phoenix `scope` blocks.
- `Rbtz.CredoChecks.Design.NoSpecs`: Forbids `@spec` — without Dialyzer nothing checks it, so it drifts from the code and misleads readers. `@type`, `@typep`, `@opaque` and `@callback` are allowed.
- `Rbtz.CredoChecks.Design.OneModulePerFile`: Requires one module per file under `lib/` — flags nested and sibling modules. Exception modules (`defexception`) and struct-only modules (`defstruct` plus attributes) may stay with their owner, before or after it; modules generated inside `quote` are ignored.
- `Rbtz.CredoChecks.Design.PreferLogsterInLib`: Forbids the standard `Logger` module in application code under `lib/` — use [Logster](https://hex.pm/packages/logster) instead.
- `Rbtz.CredoChecks.Design.RawHtmlElementsInHeex`: Forbids raw `<button>`, `<input>`, `<select>`, `<textarea>`, and `<a>` in HEEx — use the app's components instead.
- `Rbtz.CredoChecks.Design.RawSvgInHeex`: Forbids raw `<svg>` tags in HEEx templates.

### Readability

- `Rbtz.CredoChecks.Readability.ClassAttrFormatting`: Requires interpolated HEEx `class={...}` attributes with multiple values to use list syntax (`class={[...]}`) — bare top-level commas, such as an unparenthesized `if`, fail to compile or parse as a tuple.
- `Rbtz.CredoChecks.Readability.HttpStatusCodeStyle`: Enforces the status-code style Phoenix generators use — atoms (`:not_found`) in application code, integers (`404`) in test files — for `send_resp`, `put_status`, `resp` and the `Phoenix.ConnTest` helpers (`json_response`, `html_response`, `response`, `redirected_to`, `assert_error_sent`).
- `Rbtz.CredoChecks.Readability.LiveViewCallbackOrder`: Enforces the canonical callback order in `Phoenix.LiveView` modules: `mount` → `handle_params` → `handle_event` → `handle_info` → `handle_async` → helpers → `render`.
- `Rbtz.CredoChecks.Readability.ModuleAttrCollectionFormatting`: Flags multi-line collections assigned to module attributes — word sigils (`~w[...]` / `~W[...]`), lists, maps/structs, and tuples — that pack more than one item onto a line. Put one item per line so the collection is easy to scan, diff, and update. Single-line collections are unaffected, however many items they hold.
- `Rbtz.CredoChecks.Readability.PlaceholderTrailingEllipsis`: Forbids trailing ellipses (`...` or `…`) in HEEx `placeholder` attributes — placeholders should be plain text.
- `Rbtz.CredoChecks.Readability.PreferDateTimeShift`: Prefers `DateTime.shift/2` (and the `NaiveDateTime` / `Date` / `Time` equivalents) for calendar arithmetic — flags `add` with a `:minute` / `:hour` / `:day` / `:week` unit, a second offset whose integer literals multiply to whole minutes (`300`, `2 * 3600`), and every `Date.add/2`, naming the equivalent `shift` option. `add/3` stays for genuine second / millisecond offsets.
- `Rbtz.CredoChecks.Readability.PreferSelectorModuleAttributes`: Requires test selectors to be declared as module attributes — flags string-literal selectors passed to selector-taking functions (`element`, `has_element?`, `form`, `with_target`, `file_input`, `LazyHTML.query` / `filter`, `Floki.find` / `filter_out`, and DOM helpers; configurable via `:functions`, or extended via `:extra_functions`) and literal arguments to selector builders like `by_test_id` (`:selector_builders`) in test files. Sigil selectors without interpolation count as literals; bare tag names (`"h1"`, `"amp-img"`) are allowed.
- `Rbtz.CredoChecks.Readability.PreferToTimeout`: Encourages `to_timeout(minute: 15)` (Elixir 1.17+) over Erlang's `:timer.seconds/1`, `:timer.minutes/1`, `:timer.hours/1`, and `:timer.hms/3`.
- `Rbtz.CredoChecks.Readability.PreferVerifiedRoutes`: Requires `~p` for in-app paths — flags raw `"/path"` strings in `push_navigate` / `push_patch` / `redirect` `to:`, HEEx `navigate=` / `patch=` attributes, and (in tests) `live`, the `Phoenix.ConnTest` request helpers, and `assert_redirect` / `assert_patch`, and comparisons with `redirected_to(conn)`. Skips `router.ex` and paths with escape sequences, which `~p` doesn't unescape; `ignore_tags:` exempts tests tagged for paths `~p` can't express.
- `Rbtz.CredoChecks.Readability.ReqTestCallStyle`: Enforces the call style Req's docs use for `Req.Test.expect` / `Req.Test.stub` — the name is the first argument, not piped in (`Req.Test.stub/2` returns `:ok`, so piped chains break).
- `Rbtz.CredoChecks.Readability.TopLevelAliasImportRequire`: Ensures `alias`, `import`, and `require` statements appear only at the top level of a module.

### Refactor

- `Rbtz.CredoChecks.Refactor.PreferEctoMigrationHelper`: Discourages raw SQL `execute("...")` in Ecto migrations when an equivalent migration helper exists (e.g. `CREATE TABLE`, `ALTER TABLE`, `CREATE INDEX`). Raw SQL for `CREATE EXTENSION`, data backfills, etc. is allowed.
- `Rbtz.CredoChecks.Refactor.PreferTextColumns`: Ensures Ecto migrations use `:text` rather than `:string` for column types.
- `Rbtz.CredoChecks.Refactor.PreferToFormInTemplates`: Forbids passing a raw `@changeset` to a `<form>` / `<.form>` in HEEx — wrap with `to_form/2` and pass `@form` instead.
- `Rbtz.CredoChecks.Refactor.RawHtmlMatchInLiveViewTests`: Forbids `=~` matches against string literals in LiveView test files.

### Warning

- `Rbtz.CredoChecks.Warning.AppModuleInMigration`: Forbids referencing the app's own modules (schemas, contexts) from Ecto migrations — the migration runs the code as deployed, so later changes break or alter it. Modules ending in `MigrationHelpers` are allowed (`allowed_suffixes:`).
- `Rbtz.CredoChecks.Warning.ApplicationPutEnvInTests`: Forbids `Application.put_env` / `Application.put_all_env` in test files — application env is global, so it forces `async: false` and an `on_exit` restore; stub a function that reads the value instead. `test_helper.exs` is exempt.
- `Rbtz.CredoChecks.Warning.AssertNonEmptyBeforeIterate`: Requires tests that iterate a collection with `assert`/`refute` inside to first assert the collection is non-empty.
- `Rbtz.CredoChecks.Warning.BlockingCallInLiveView`: Forbids blocking calls (`Process.sleep`, `Task.await`, `receive` without `after`, `Req` and other `modules:`) in LiveView/LiveComponent `mount`, `handle_params`, `handle_event`, `handle_info` and `update` — the page can't respond until they return. Use `start_async/3` or `assign_async/3`.
- `Rbtz.CredoChecks.Warning.BooleanDataAttrCoalescesNil`: Requires boolean `data-*` attributes in HEEx to coalesce with `nil` (e.g. `data-disabled={@disabled || nil}`) so the attribute is omitted when falsy.
- `Rbtz.CredoChecks.Warning.CastProgrammaticForeignKey`: Forbids casting `*_id` foreign-key fields in `Ecto.Changeset.cast/3,4` — set programmatic foreign keys on the struct or with `put_change/3` (`allowed_fields:` exempts user-selectable foreign keys).
- `Rbtz.CredoChecks.Warning.CorsicaWildcardWithCredentials`: Forbids combining `origins: "*"` (or a list containing `"*"`) with `allow_credentials: true` in `plug Corsica` or `use Corsica.Router`.
- `Rbtz.CredoChecks.Warning.CredoDisableWithoutCheck`: Requires every `# credo:disable-*` comment to name the check it disables — a bare one silences every check on that line, range or file, including issues added later.
- `Rbtz.CredoChecks.Warning.DestructureKeywordValidateAsMap`: Requires destructuring `Keyword.validate!/2` results as a map (`%{a: a} = opts |> Keyword.validate!(a: 1) |> Map.new()`) instead of a keyword-list pattern, which depends on the caller's key order.
- `Rbtz.CredoChecks.Warning.DisableMigrationLock`: Forbids `@disable_migration_lock true` in Ecto migration files.
- `Rbtz.CredoChecks.Warning.DoubleEncodeInVerifiedRoute`: Forbids calling `URI.encode*` inside Phoenix `~p` verified routes (in Elixir code and HEEx templates) — `~p` already URL-encodes interpolated segments and query values.
- `Rbtz.CredoChecks.Warning.DstUnsafeDateTimeNewBang`: Forbids `DateTime.new!/3,4` with a time zone other than `"Etc/UTC"` in application code — DST gaps and ambiguous times raise `ArgumentError`; use `DateTime.new/3`. Test files are skipped.
- `Rbtz.CredoChecks.Warning.EnumAtInLoop`: Forbids indexing a list by a loop variable with `Enum.at`/`Enum.fetch` inside `for` or an `Enum`/`Stream` callback — each call walks the list from its head, so the loop is quadratic. Use `Enum.zip`/`Enum.with_index` or a tuple.
- `Rbtz.CredoChecks.Warning.EnumEachInHeex`: Forbids `<% Enum.each %>` and other side-effecting EEx constructs in HEEx templates.
- `Rbtz.CredoChecks.Warning.ExpensiveCallInTemplate`: Forbids `Repo` and `Req` calls (and any `modules:` you add, such as contexts) in HEEx templates — they run on every render. Load the data in a callback and render the assign.
- `Rbtz.CredoChecks.Warning.ExternalUrlInLinkNavigate`: Forbids external `http://` or `https://` URLs in `<.link navigate=...>` / `patch=...` — use `href` for external URLs.
- `Rbtz.CredoChecks.Warning.IncompleteBodyReaderMatch`: Forbids `{:ok, _, _} = Plug.Conn.read_body(...)` in application code — handle `{:ok, ...}`, `{:more, ...}`, and `{:error, ...}` with `case`. Test files are skipped.
- `Rbtz.CredoChecks.Warning.LimitWithoutStableOrder`: Requires Ecto queries with `limit` to `order_by` a unique column (`unique_fields:`, default `[:id]`) — otherwise the rows returned, and pages, change between calls. `limit(1)` without an order, variable bases and dynamic orders are skipped.
- `Rbtz.CredoChecks.Warning.LiveViewFormCanBeRehydrated`: Ensures LiveView forms (with `phx-submit`) also carry `id` and `phx-change` so state survives deploys and reconnects.
- `Rbtz.CredoChecks.Warning.LocalhostInProdCheckOrigin`: Forbids localhost origins (`http://localhost...`, `127.0.0.1`) in Phoenix `check_origin:` configuration inside `:prod` config blocks or `config/prod.exs`.
- `Rbtz.CredoChecks.Warning.MembershipInMapKeys`: Forbids testing key membership through `Map.keys/1` (`key in Map.keys(map)`, `Enum.member?(Map.keys(map), key)`) — use the constant-time `Map.has_key?/2`.
- `Rbtz.CredoChecks.Warning.NilUnsafeUpdateChange`: Forbids passing `&String.trim/1`, `&String.upcase/1`, `&String.downcase/1`, `&String.trim_leading/1`, or `&String.trim_trailing/1` directly to `Ecto.Changeset.update_change/3` — it raises `FunctionClauseError` when a field is cleared to `nil`.
- `Rbtz.CredoChecks.Warning.NoCoverallsIgnore`: Forbids `# coveralls-ignore-*` markers — test the code, or delete it if nothing needs it.
- `Rbtz.CredoChecks.Warning.NotNullColumnWithoutDefault`: Forbids adding a `null: false` column (or `timestamps()`) without a `default:` inside `alter table` in a migration — it fails on any table that already has rows, which tests and fresh dev databases don't catch. Tables created in the same migration are skipped.
- `Rbtz.CredoChecks.Warning.ObanUniqueOptions`: Requires `use Oban.Worker` / `use Oban.Pro.Worker` with a literal `unique:` (or `unique: true`) to state `period:` — Oban's default dedupes for only 60 seconds — and to pair `period: :infinity` with `states: :incomplete`, since the default states block re-enqueueing once a job completes. When `perform/1` reads the job's args, it also requires `keys:`, since comparing the full args lets duplicates through once an arg outside the job's identity is added. Finite periods and computed values are left alone.
- `Rbtz.CredoChecks.Warning.ObanWorkerWithoutQueue`: Requires `use Oban.Worker` / `use Oban.Pro.Worker` to set `queue:` — without it jobs go to `:default`, and if the app doesn't start that queue they are inserted and never run.
- `Rbtz.CredoChecks.Warning.PhxClickAwayWithoutId`: Requires every element with `phx-click-away` to also carry an `id` attribute.
- `Rbtz.CredoChecks.Warning.PhxHookComponentWithoutStableId`: Requires function components whose template uses `phx-hook` to bind the hook target to a stable DOM `id` — either a literal (`id="foo"`) or `id={@name}` bound to an attr declared with `required: true` or a binary `default:`.
- `Rbtz.CredoChecks.Warning.PhxHookWithoutId`: Requires every element with `phx-hook` to also carry an `id` attribute.
- `Rbtz.CredoChecks.Warning.PhxUpdateStreamWithoutId`: Requires every element with `phx-update="stream"` to also carry an `id` attribute.
- `Rbtz.CredoChecks.Warning.PipePrecedence`: Requires parentheses around an operator expression on the left of `|>` — `|>` binds more loosely than `<>`, `++`, `--`, `in`, `not in` and arithmetic, so `"Hello " <> name |> String.capitalize()` pipes the whole string, not `name`.
- `Rbtz.CredoChecks.Warning.PreferGetFieldOnChangeset`: Requires `Ecto.Changeset.get_field/2` over `changeset.field` or `changeset[:field]` — direct access returns the original field, not the changeset's current (potentially changed) value, which is a frequent source of subtle bugs.
- `Rbtz.CredoChecks.Warning.PushEventSocketBinding`: Requires the result of `push_event/3` to be reassigned to `socket`.
- `Rbtz.CredoChecks.Warning.QuadraticAccumulation`: Forbids appending to an accumulator with `++` in `Enum.reduce`-style callbacks, `for ... reduce:` and recursive functions — every iteration copies the whole list. Prepend and `Enum.reverse/1` once.
- `Rbtz.CredoChecks.Warning.RepoAllThenTrim`: Forbids counting, emptiness checks or picking rows from a `Repo.all` result in Elixir (`Enum.count`, `length`, `Enum.empty?`, `hd`, `List.first`, `Enum.take`, …) in `.ex` files — use `Repo.aggregate`, `Repo.exists?` or `limit`. Calls with a callback are left alone.
- `Rbtz.CredoChecks.Warning.RepoInLoop`: Forbids `Repo` calls inside `for` and `Enum`/`Stream`/`Task.async_stream` callbacks in `.ex` files — one query per item (N+1). Query or write the batch at once; `insert_all`/`update_all`/`delete_all` are allowed.
- `Rbtz.CredoChecks.Warning.ReqTestWithoutVerifyOnExit`: Requires test modules that mock HTTP with `Req.Test.stub`/`expect` to call `Req.Test.verify_on_exit!/0` in a `setup`/`setup_all` block.
- `Rbtz.CredoChecks.Warning.SetMimicGlobal`: Forbids enabling Mimic in global mode (`set_mimic_global`) inside test files.
- `Rbtz.CredoChecks.Warning.SortToPickOne`: Forbids sorting a list only to take one element (`Enum.sort |> hd()`, `List.first`, `List.last`, `Enum.at(0)`, `Enum.take(1)`) — use `Enum.min/max` or `min_by/max_by`, one pass instead of a full sort.
- `Rbtz.CredoChecks.Warning.StringInterpolationInClassAttr`: Forbids string interpolation inside HEEx `class=` attributes — Tailwind's static class extractor can't see interpolated classes, so they silently don't ship in the compiled CSS.
- `Rbtz.CredoChecks.Warning.StructUpdateBeforeChangeset`: Forbids updating a struct (`%{s | ...}`, `Map.put`, `Map.merge`, `struct/2`) and then building a changeset from it — the value is data, not a change, so `Repo.update` silently skips it. Use `put_change/3`.
- `Rbtz.CredoChecks.Warning.TargetBlankWithoutNoopener`: Requires HEEx tags with `target="_blank"` to include `noopener` in `rel` (e.g. `rel="noopener noreferrer"`).
- `Rbtz.CredoChecks.Warning.TaskAsyncStreamWithoutOnTimeout`: Requires `on_timeout: :kill_task` on `Task.async_stream`, `Task.Supervisor.async_stream`, and `Task.Supervisor.async_stream_nolink` so timed-out tasks yield `{:exit, :timeout}` instead of crashing the caller.
- `Rbtz.CredoChecks.Warning.UnboundedZlibGunzip`: Forbids `:zlib.gunzip/1` in application code (gzip-bomb risk) — use bounded `:zlib.safeInflate/2` streaming instead. Test files are skipped.
- `Rbtz.CredoChecks.Warning.UndeclaredExternalResource`: Requires modules that read files at compile time (`File.read!` in a module attribute or `unquote`) to declare `@external_resource`, and modules that list directories at compile time (`Path.wildcard`, `File.ls`) to define `__mix_recompile__?/0` — otherwise edited or added files don't recompile the module.
- `Rbtz.CredoChecks.Warning.UnescapedLikeInput`: Requires values interpolated or concatenated into an Ecto `like`/`ilike` pattern (`^"%#{search}%"`) to be wrapped in an escape function (`escape_functions:`, default `escape_like`) — otherwise `%` and `_` in the input act as wildcards.
- `Rbtz.CredoChecks.Warning.UnhandledAsyncResult`: Requires every `start_async` with a literal atom name to have a `handle_async/3` clause for that name — otherwise the LiveView crashes when the task finishes.
- `Rbtz.CredoChecks.Warning.UnhandledInfoMessage`: Requires messages a LiveView or GenServer sends itself (`send(self(), ...)`, `Process.send_after`, `:timer.send_interval`) to match a `handle_info/2` clause, and PubSub subscribers to define `handle_info/2` — otherwise the message crashes the LiveView when it arrives.
- `Rbtz.CredoChecks.Warning.UnhandledLiveViewEvent`: Requires every literal event a LiveView template sends to itself (`phx-click`, `phx-submit`, `phx-change`, … and `JS.push`) to have a `handle_event/3` clause — and in a LiveComponent, every event targeted at `@myself`. A missing clause crashes the LiveView only when the event fires.
- `Rbtz.CredoChecks.Warning.UnmatchedRepoUpdateAll`: Requires pattern-matching `Repo.update_all` results under `lib/` (`{1, nil} = ...` when exactly one row should change, at minimum `{_, nil} = ...`) — flags a dropped statement or a match against `_` / `_name`, since an update that matches no rows is otherwise silent.
- `Rbtz.CredoChecks.Warning.UnnamedOtpProcess`: Requires `DynamicSupervisor` and `Registry` child specs to declare a `:name`.
- `Rbtz.CredoChecks.Warning.UntrackedTemplateVariable`: Forbids assigning variables in HEEx (`<% total = ... %>`) and passing `assigns` itself in template expressions in LiveViews and LiveComponents — LiveView can't change-track either, so they re-render on every change.

## Installation and configuration

1. Add `rbtz_credo_checks` to your `mix.exs` dependencies:

   ```elixir
   def deps do
     [
       {:rbtz_credo_checks, "~> 0.1", only: [:dev, :test], runtime: false}
     ]
   end
   ```

2. Run `mix deps.get`.

3. Enable the checks in your `.credo.exs`. The recommended way is `Rbtz.CredoChecks.all/0`,
   which returns every check as a `{module, opts}` tuple ready to append to your `enabled:`
   list. It stays in sync automatically as this library adds checks — there's nothing to
   hand-maintain:

   ```elixir
   %{
     configs: [
       %{
         checks: %{
           enabled:
             [
               # ...your Credo built-in checks...
             ] ++ Rbtz.CredoChecks.all()
         }
       }
     ]
   }
   ```

### Customising and disabling checks

Use `Rbtz.CredoChecks.all_replacing/1` with a list of `{module, opts}` replacements. Each is
matched by module name and replaces that check's options, leaving every other check untouched.

To **customise a check's options**, pass a keyword list:

```elixir
Rbtz.CredoChecks.all_replacing([
  {Rbtz.CredoChecks.Design.CnInClassList, helper_name: "classes"}
])
```

To **disable a check**, pass `false` as its options — Credo treats `{check, false}` as
disabled, so the check stays in the list but is turned off:

```elixir
Rbtz.CredoChecks.all_replacing([
  {Rbtz.CredoChecks.Design.PreferLogsterInLib, false}
])
```

You can combine both, and replacements naming a module that isn't one of these checks raise
an `ArgumentError`, so typos surface immediately:

```elixir
enabled:
  [
    # ...your Credo built-in checks...
  ] ++
    Rbtz.CredoChecks.all_replacing([
      {Rbtz.CredoChecks.Design.CnInClassList, helper_name: "classes"},
      {Rbtz.CredoChecks.Design.PreferLogsterInLib, false}
    ])
```

### Enabling checks individually

If you'd rather not enable everything, you can skip the helpers and list the checks by hand
in your `enabled:` list. This is the full set `Rbtz.CredoChecks.all/0` returns — drop any you
don't want, and add a second tuple element to customise a check (or `false` to disable it):

```elixir
enabled:
  [
    # ...your Credo built-in checks...

    {Rbtz.CredoChecks.Design.BareScriptInHeex, []},
    {Rbtz.CredoChecks.Design.CnInClassList, []},
    {Rbtz.CredoChecks.Design.CustomAliasInRouterScope, []},
    {Rbtz.CredoChecks.Design.NoSpecs, []},
    {Rbtz.CredoChecks.Design.OneModulePerFile, []},
    {Rbtz.CredoChecks.Design.PreferLogsterInLib, []},
    {Rbtz.CredoChecks.Design.RawHtmlElementsInHeex, []},
    {Rbtz.CredoChecks.Design.RawSvgInHeex, []},
    {Rbtz.CredoChecks.Readability.ClassAttrFormatting, []},
    {Rbtz.CredoChecks.Readability.HttpStatusCodeStyle, []},
    {Rbtz.CredoChecks.Readability.LiveViewCallbackOrder, []},
    {Rbtz.CredoChecks.Readability.ModuleAttrCollectionFormatting, []},
    {Rbtz.CredoChecks.Readability.PlaceholderTrailingEllipsis, []},
    {Rbtz.CredoChecks.Readability.PreferDateTimeShift, []},
    {Rbtz.CredoChecks.Readability.PreferSelectorModuleAttributes, []},
    {Rbtz.CredoChecks.Readability.PreferToTimeout, []},
    {Rbtz.CredoChecks.Readability.PreferVerifiedRoutes, []},
    {Rbtz.CredoChecks.Readability.ReqTestCallStyle, []},
    {Rbtz.CredoChecks.Readability.TopLevelAliasImportRequire, []},
    {Rbtz.CredoChecks.Refactor.PreferEctoMigrationHelper, []},
    {Rbtz.CredoChecks.Refactor.PreferTextColumns, []},
    {Rbtz.CredoChecks.Refactor.PreferToFormInTemplates, []},
    {Rbtz.CredoChecks.Refactor.RawHtmlMatchInLiveViewTests, []},
    {Rbtz.CredoChecks.Warning.AppModuleInMigration, []},
    {Rbtz.CredoChecks.Warning.ApplicationPutEnvInTests, []},
    {Rbtz.CredoChecks.Warning.AssertNonEmptyBeforeIterate, []},
    {Rbtz.CredoChecks.Warning.BlockingCallInLiveView, []},
    {Rbtz.CredoChecks.Warning.BooleanDataAttrCoalescesNil, []},
    {Rbtz.CredoChecks.Warning.CastProgrammaticForeignKey, []},
    {Rbtz.CredoChecks.Warning.CorsicaWildcardWithCredentials, []},
    {Rbtz.CredoChecks.Warning.CredoDisableWithoutCheck, []},
    {Rbtz.CredoChecks.Warning.DestructureKeywordValidateAsMap, []},
    {Rbtz.CredoChecks.Warning.DisableMigrationLock, []},
    {Rbtz.CredoChecks.Warning.DoubleEncodeInVerifiedRoute, []},
    {Rbtz.CredoChecks.Warning.DstUnsafeDateTimeNewBang, []},
    {Rbtz.CredoChecks.Warning.EnumAtInLoop, []},
    {Rbtz.CredoChecks.Warning.EnumEachInHeex, []},
    {Rbtz.CredoChecks.Warning.ExpensiveCallInTemplate, []},
    {Rbtz.CredoChecks.Warning.ExternalUrlInLinkNavigate, []},
    {Rbtz.CredoChecks.Warning.IncompleteBodyReaderMatch, []},
    {Rbtz.CredoChecks.Warning.LimitWithoutStableOrder, []},
    {Rbtz.CredoChecks.Warning.LiveViewFormCanBeRehydrated, []},
    {Rbtz.CredoChecks.Warning.LocalhostInProdCheckOrigin, []},
    {Rbtz.CredoChecks.Warning.MembershipInMapKeys, []},
    {Rbtz.CredoChecks.Warning.NilUnsafeUpdateChange, []},
    {Rbtz.CredoChecks.Warning.NoCoverallsIgnore, []},
    {Rbtz.CredoChecks.Warning.NotNullColumnWithoutDefault, []},
    {Rbtz.CredoChecks.Warning.ObanUniqueOptions, []},
    {Rbtz.CredoChecks.Warning.ObanWorkerWithoutQueue, []},
    {Rbtz.CredoChecks.Warning.PhxClickAwayWithoutId, []},
    {Rbtz.CredoChecks.Warning.PhxHookComponentWithoutStableId, []},
    {Rbtz.CredoChecks.Warning.PhxHookWithoutId, []},
    {Rbtz.CredoChecks.Warning.PhxUpdateStreamWithoutId, []},
    {Rbtz.CredoChecks.Warning.PipePrecedence, []},
    {Rbtz.CredoChecks.Warning.PreferGetFieldOnChangeset, []},
    {Rbtz.CredoChecks.Warning.PushEventSocketBinding, []},
    {Rbtz.CredoChecks.Warning.QuadraticAccumulation, []},
    {Rbtz.CredoChecks.Warning.RepoAllThenTrim, []},
    {Rbtz.CredoChecks.Warning.RepoInLoop, []},
    {Rbtz.CredoChecks.Warning.ReqTestWithoutVerifyOnExit, []},
    {Rbtz.CredoChecks.Warning.SetMimicGlobal, []},
    {Rbtz.CredoChecks.Warning.SortToPickOne, []},
    {Rbtz.CredoChecks.Warning.StringInterpolationInClassAttr, []},
    {Rbtz.CredoChecks.Warning.StructUpdateBeforeChangeset, []},
    {Rbtz.CredoChecks.Warning.TargetBlankWithoutNoopener, []},
    {Rbtz.CredoChecks.Warning.TaskAsyncStreamWithoutOnTimeout, []},
    {Rbtz.CredoChecks.Warning.UnboundedZlibGunzip, []},
    {Rbtz.CredoChecks.Warning.UndeclaredExternalResource, []},
    {Rbtz.CredoChecks.Warning.UnescapedLikeInput, []},
    {Rbtz.CredoChecks.Warning.UnhandledAsyncResult, []},
    {Rbtz.CredoChecks.Warning.UnhandledInfoMessage, []},
    {Rbtz.CredoChecks.Warning.UnhandledLiveViewEvent, []},
    {Rbtz.CredoChecks.Warning.UnmatchedRepoUpdateAll, []},
    {Rbtz.CredoChecks.Warning.UnnamedOtpProcess, []},
    {Rbtz.CredoChecks.Warning.UntrackedTemplateVariable, []}
  ]
```

## License

MIT. See [LICENSE](LICENSE).
