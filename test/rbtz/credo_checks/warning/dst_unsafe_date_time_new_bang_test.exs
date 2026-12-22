defmodule Rbtz.CredoChecks.Warning.DstUnsafeDateTimeNewBangTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.DstUnsafeDateTimeNewBang

  test "exposes metadata from `use Credo.Check`" do
    assert DstUnsafeDateTimeNewBang.id() |> is_binary()
    assert DstUnsafeDateTimeNewBang.category() == :warning
    assert DstUnsafeDateTimeNewBang.base_priority() == :high
    assert DstUnsafeDateTimeNewBang.explanations()[:check] |> is_binary()
    assert DstUnsafeDateTimeNewBang.param_defaults() |> is_list()
    assert DstUnsafeDateTimeNewBang.param_names() |> is_list()
  end

  test "flags DateTime.new!/3,4 with non-Etc/UTC time zones (direct and piped)" do
    """
    defmodule Sample do
      def build(date, time, tz) do
        a = DateTime.new!(date, time, "America/New_York")
        b = DateTime.new!(date, time, tz)
        c = date |> DateTime.new!(time, "Europe/London")
        d = DateTime.new!(date, time, tz, Calendar.ISO)
        {a, b, c, d}
      end
    end
    """
    |> to_source_file("lib/sample.ex")
    |> run_check(DstUnsafeDateTimeNewBang)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, &{&1.trigger, &1.line_no}) == [
               {"DateTime.new!", 3},
               {"DateTime.new!", 4},
               {"DateTime.new!", 5},
               {"DateTime.new!", 6}
             ]
    end)
  end

  test "allows Etc/UTC, DateTime.new!/2, DateTime.new/3, and skips test files" do
    """
    defmodule Sample do
      def build(date, time, tz) do
        a = DateTime.new!(date, time)
        b = DateTime.new!(date, time, "Etc/UTC")
        c = date |> DateTime.new!(time, "Etc/UTC")
        d = DateTime.new!(date, time, "Etc/UTC", Calendar.ISO)
        e = DateTime.new(date, time, tz)
        {a, b, c, d, e}
      end
    end
    """
    |> to_source_file("lib/sample.ex")
    |> run_check(DstUnsafeDateTimeNewBang)
    |> refute_issues()

    """
    defmodule SampleTest do
      def fixture, do: DateTime.new!(~D[2025-06-15], ~T[12:00:00], "America/New_York")
    end
    """
    |> to_source_file("test/sample_test.exs")
    |> run_check(DstUnsafeDateTimeNewBang)
    |> refute_issues()
  end
end
