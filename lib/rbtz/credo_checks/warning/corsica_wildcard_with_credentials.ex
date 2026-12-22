defmodule Rbtz.CredoChecks.Warning.CorsicaWildcardWithCredentials do
  use Credo.Check,
    id: "RBTZ0092",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Forbids combining `origins: "*"` (or a list containing `"*"`) with
      `allow_credentials: true` in `plug Corsica` or `use Corsica.Router`.

      Browsers reject `Access-Control-Allow-Origin: *` with
      `Access-Control-Allow-Credentials: true`, and Corsica reflects the
      caller's `Origin` header when configured this way, exposing
      credentialed endpoints to arbitrary third-party origins.

      Either list explicit trusted origins or set `allow_credentials: false`.

      # Bad

          plug Corsica,
            origins: "*",
            allow_credentials: true

      # Good

          plug Corsica,
            origins: ["https://example.com"],
            allow_credentials: true

          plug Corsica,
            origins: "*",
            allow_credentials: false
      """
    ]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    Enum.reverse(result.issues)
  end

  defp walk({:plug, meta, [{:__aliases__, _, [:Corsica]}, opts]} = ast, ctx) when is_list(opts) do
    {ast, check_opts(opts, meta, ctx)}
  end

  defp walk({:use, meta, [{:__aliases__, _, [:Corsica, :Router]}, opts]} = ast, ctx)
       when is_list(opts) do
    {ast, check_opts(opts, meta, ctx)}
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp check_opts(opts, meta, ctx) do
    if Keyword.get(opts, :allow_credentials) == true and
         wildcard_origin?(Keyword.get(opts, :origins)) do
      put_issue(ctx, issue_for(ctx, meta))
    else
      ctx
    end
  end

  defp wildcard_origin?("*"), do: true
  defp wildcard_origin?(origins) when is_list(origins), do: Enum.member?(origins, "*")
  defp wildcard_origin?(_origins), do: false

  defp issue_for(ctx, meta) do
    format_issue(ctx,
      message:
        ~s|Do not combine `origins: "*"` with `allow_credentials: true` in Corsica — | <>
          "use an explicit list of trusted origins or disable credentials.",
      trigger: "Corsica",
      line_no: meta[:line]
    )
  end
end
