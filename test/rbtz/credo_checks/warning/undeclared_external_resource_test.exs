defmodule Rbtz.CredoChecks.Warning.UndeclaredExternalResourceTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.UndeclaredExternalResource

  test "exposes metadata from `use Credo.Check`" do
    assert UndeclaredExternalResource.id() |> is_binary()
    assert UndeclaredExternalResource.category() |> is_atom()
    assert UndeclaredExternalResource.base_priority() |> is_atom()
    assert UndeclaredExternalResource.explanations()[:check] |> is_binary()
    assert UndeclaredExternalResource.param_defaults() |> is_list()
    assert UndeclaredExternalResource.param_names() |> is_list()
  end

  defp run(source, filename \\ "lib/my_app/data.ex") do
    source
    |> to_source_file(filename)
    |> run_check(UndeclaredExternalResource)
  end

  test "flags a compile-time read without `@external_resource`" do
    """
    defmodule MyApp.Data do
      @countries "priv/countries.json" |> File.read!() |> JSON.decode!()

      def countries, do: @countries
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 2
      assert issue.trigger == "File.read!"
      assert issue.message =~ "`@external_resource`"
    end)
  end

  test "flags reads in module-level code, including comprehensions and closures" do
    """
    defmodule MyApp.Data do
      for name <- ["a", "b"] do
        def unquote(String.to_atom(name))(), do: unquote(File.read!(name))
      end

      load = fn path -> File.stream!(path) |> Enum.to_list() end
      @lines load.("priv/lines.txt")
      @raw Enum.map(["x"], &File.read/1)
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [3, 6, 8]
    end)
  end

  test "flags a directory listing without `__mix_recompile__?/0`, even with `@external_resource`" do
    """
    defmodule MyApp.Icons do
      @paths Path.wildcard("priv/icons/*.svg")
      for path <- @paths, do: @external_resource(path)
      @names File.ls!("priv/flags")
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [2, 4]
      assert Enum.all?(issues, &(&1.message =~ "`__mix_recompile__?/0`"))
    end)
  end

  test "does not flag declared reads, recompile hooks, runtime reads, or scripts" do
    """
    defmodule MyApp.Data do
      @path "priv/countries.json"
      @external_resource @path
      @countries @path |> File.read!() |> JSON.decode!()

      def countries, do: @countries
      def reload, do: File.read!(@path)
      defp listing, do: File.ls!("priv")
      defmacro embed(path), do: quote(do: File.read!(unquote(path)))
    end

    defmodule MyApp.Icons do
      @paths Path.wildcard("priv/icons/*.svg")
      @icons Map.new(@paths, &{Path.basename(&1), File.read!(&1)})

      def __mix_recompile__?, do: Path.wildcard("priv/icons/*.svg") != @paths
    end

    defmodule MyApp.Outer do
      @external_resource "priv/outer.txt"

      defmodule Inner do
        def read, do: File.read!("priv/inner.txt")
      end
    end
    """
    |> run()
    |> refute_issues()

    """
    defmodule MyApp.DataTest do
      @fixture File.read!("test/fixtures/countries.json")
    end
    """
    |> run("test/my_app/data_test.exs")
    |> refute_issues()
  end

  test "checks nested modules on their own" do
    """
    defmodule MyApp.Outer do
      @external_resource "priv/outer.txt"
      @outer File.read!("priv/outer.txt")

      defmodule Inner do
        @inner File.read!("priv/inner.txt")
      end
    end
    """
    |> run()
    |> assert_issue(fn issue -> assert issue.line_no == 6 end)
  end
end
