defmodule Rbtz.CredoChecks.Warning.IncompleteBodyReaderMatchTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.IncompleteBodyReaderMatch

  test "exposes metadata from `use Credo.Check`" do
    assert IncompleteBodyReaderMatch.id() |> is_binary()
    assert IncompleteBodyReaderMatch.category() == :warning
    assert IncompleteBodyReaderMatch.base_priority() == :high
    assert IncompleteBodyReaderMatch.explanations()[:check] |> is_binary()
    assert IncompleteBodyReaderMatch.param_defaults() |> is_list()
    assert IncompleteBodyReaderMatch.param_names() |> is_list()
  end

  test "flags {:ok, _, _} = Plug.Conn.read_body direct, aliased, imported, and piped calls" do
    """
    defmodule SampleReader do
      alias Plug.Conn
      import Plug.Conn

      def one(conn, opts) do
        {:ok, body, conn} = Plug.Conn.read_body(conn, opts)
        {:ok, body, conn}
      end

      def two(conn) do
        {:ok, body, conn} = Conn.read_body(conn)
        {:ok, body, conn}
      end

      def three(conn, opts) do
        {:ok, body, conn} = conn |> Plug.Conn.read_body(opts)
        {:ok, body, conn}
      end

      def four(conn) do
        {:ok, body, conn} = read_body(conn)
        {:ok, body, conn}
      end
    end
    """
    |> to_source_file("lib/sample_reader.ex")
    |> run_check(IncompleteBodyReaderMatch)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, &{&1.trigger, &1.line_no}) == [
               {"read_body", 6},
               {"read_body", 11},
               {"read_body", 16},
               {"read_body", 21}
             ]
    end)
  end

  test "allows case handling, other calls, and skips test files" do
    """
    defmodule SampleReader do
      def read(conn, opts) do
        {:ok, a, b} = OtherModule.read_body(conn, opts)
        {:ok, c, d} = other_fn(a, b)
        {:ok, e, f} = {c, d, :ok}

        case Plug.Conn.read_body(conn, opts) do
          {:ok, body, conn} -> {:ok, body, {conn, e, f}}
          {:more, partial, conn} -> {:more, partial, conn}
          {:error, reason} -> {:error, reason}
        end
      end
    end
    """
    |> to_source_file("lib/sample_reader.ex")
    |> run_check(IncompleteBodyReaderMatch)
    |> refute_issues()

    """
    defmodule SampleReaderTest do
      def read(conn) do
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        {body, conn}
      end
    end
    """
    |> to_source_file("test/sample_reader_test.exs")
    |> run_check(IncompleteBodyReaderMatch)
    |> refute_issues()
  end
end
