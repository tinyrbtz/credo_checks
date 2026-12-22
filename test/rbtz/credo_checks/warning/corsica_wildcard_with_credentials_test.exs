defmodule Rbtz.CredoChecks.Warning.CorsicaWildcardWithCredentialsTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.CorsicaWildcardWithCredentials

  test "exposes metadata from `use Credo.Check`" do
    assert CorsicaWildcardWithCredentials.id() |> is_binary()
    assert CorsicaWildcardWithCredentials.category() == :warning
    assert CorsicaWildcardWithCredentials.base_priority() == :high
    assert CorsicaWildcardWithCredentials.explanations()[:check] |> is_binary()
    assert CorsicaWildcardWithCredentials.param_defaults() |> is_list()
    assert CorsicaWildcardWithCredentials.param_names() |> is_list()
  end

  test ~s|flags plug Corsica with origins: "*" and allow_credentials: true| do
    """
    defmodule SampleRouter do
      plug Corsica,
        origins: "*",
        allow_credentials: true
    end
    """
    |> to_source_file()
    |> run_check(CorsicaWildcardWithCredentials)
    |> assert_issue(fn issue ->
      assert issue.trigger == "Corsica"
      assert issue.line_no == 2
    end)
  end

  test ~s|flags list origins containing "*" and use Corsica.Router| do
    """
    defmodule SampleCors do
      use Corsica.Router,
        origins: ["https://example.com", "*"],
        allow_credentials: true
    end
    """
    |> to_source_file()
    |> run_check(CorsicaWildcardWithCredentials)
    |> assert_issue(fn issue ->
      assert issue.trigger == "Corsica"
      assert issue.line_no == 2
    end)
  end

  test "allows explicit origins with credentials, wildcard without credentials, and missing origins" do
    """
    defmodule SampleRouter do
      plug Corsica,
        origins: ["https://example.com"],
        allow_credentials: true

      plug Corsica,
        origins: "*",
        allow_credentials: false

      plug Corsica,
        origins: "*"

      plug Corsica,
        allow_credentials: true
    end
    """
    |> to_source_file()
    |> run_check(CorsicaWildcardWithCredentials)
    |> refute_issues()
  end
end
