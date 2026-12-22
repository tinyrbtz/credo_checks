defmodule Rbtz.CredoChecks.Warning.UnboundedZlibGunzip do
  use Credo.Check,
    id: "RBTZ0094",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Forbids `:zlib.gunzip/1` in application code.

      `:zlib.gunzip/1` decompresses the entire input into memory at once with
      no output size limit, making the node vulnerable to zip/gzip bombs where
      a tiny compressed payload expands to gigabytes and exhausts memory.

      Stream decompression with `:zlib.open/0`, `:zlib.inflateInit/2`, and
      `:zlib.safeInflate/2` (or chunked `:zlib.inflate/2`) while enforcing a
      maximum decompressed byte budget.

      Test files are skipped, since tests commonly decompress known small
      fixtures with `:zlib.gunzip/1`.

      # Bad

          body = :zlib.gunzip(compressed)

      # Good

          z = :zlib.open()
          :ok = :zlib.inflateInit(z, 31)
          # loop with :zlib.safeInflate/2 while tracking total bytes <= max_bytes
          :zlib.close(z)
      """
    ]

  alias Rbtz.CredoChecks.TestSource

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    if TestSource.test_file?(source_file.filename) do
      []
    else
      ctx = Context.build(source_file, params, __MODULE__)
      result = Credo.Code.prewalk(source_file, &walk/2, ctx)
      Enum.reverse(result.issues)
    end
  end

  defp walk({:|>, _, [_lhs, {{:., _, [:zlib, :gunzip]}, meta, []}]} = ast, ctx) do
    {ast, put_issue(ctx, issue_for(ctx, meta))}
  end

  defp walk({{:., _, [:zlib, :gunzip]}, meta, [_arg]} = ast, ctx) do
    {ast, put_issue(ctx, issue_for(ctx, meta))}
  end

  defp walk({:&, meta, [{:/, _, [{{:., _, [:zlib, :gunzip]}, _, []}, 1]}]} = ast, ctx) do
    {ast, put_issue(ctx, issue_for(ctx, meta))}
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp issue_for(ctx, meta) do
    format_issue(ctx,
      message:
        "`:zlib.gunzip/1` decompresses without a size limit (gzip-bomb risk). " <>
          "Use `:zlib.inflateInit/2` and bounded `:zlib.safeInflate/2` streaming instead.",
      trigger: ":zlib.gunzip",
      line_no: meta[:line]
    )
  end
end
