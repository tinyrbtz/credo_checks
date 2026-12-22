defmodule Rbtz.CredoChecks.Warning.UnboundedZlibGunzipTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.UnboundedZlibGunzip

  test "exposes metadata from `use Credo.Check`" do
    assert UnboundedZlibGunzip.id() |> is_binary()
    assert UnboundedZlibGunzip.category() == :warning
    assert UnboundedZlibGunzip.base_priority() == :high
    assert UnboundedZlibGunzip.explanations()[:check] |> is_binary()
    assert UnboundedZlibGunzip.param_defaults() |> is_list()
    assert UnboundedZlibGunzip.param_names() |> is_list()
  end

  test "flags direct, piped, and captured :zlib.gunzip/1 calls" do
    """
    defmodule Sample do
      def decode(bin, list) do
        a = :zlib.gunzip(bin)
        b = bin |> :zlib.gunzip()
        c = Enum.map(list, &:zlib.gunzip/1)
        {a, b, c}
      end
    end
    """
    |> to_source_file("lib/sample.ex")
    |> run_check(UnboundedZlibGunzip)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, &{&1.trigger, &1.line_no}) == [
               {":zlib.gunzip", 3},
               {":zlib.gunzip", 4},
               {":zlib.gunzip", 5}
             ]
    end)
  end

  test "allows bounded :zlib.inflate streaming and skips test files" do
    """
    defmodule Sample do
      def inflate_stream(z, chunk) do
        :zlib.safeInflate(z, chunk)
      end
    end
    """
    |> to_source_file("lib/sample.ex")
    |> run_check(UnboundedZlibGunzip)
    |> refute_issues()

    """
    defmodule SampleTest do
      def check(body), do: :zlib.gunzip(body)
    end
    """
    |> to_source_file("test/sample_test.exs")
    |> run_check(UnboundedZlibGunzip)
    |> refute_issues()
  end
end
