defmodule Rbtz.CredoChecks.Warning.LocalhostInProdCheckOriginTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.LocalhostInProdCheckOrigin

  test "exposes metadata from `use Credo.Check`" do
    assert LocalhostInProdCheckOrigin.id() |> is_binary()
    assert LocalhostInProdCheckOrigin.category() == :warning
    assert LocalhostInProdCheckOrigin.base_priority() == :high
    assert LocalhostInProdCheckOrigin.explanations()[:check] |> is_binary()
    assert LocalhostInProdCheckOrigin.param_defaults() |> is_list()
    assert LocalhostInProdCheckOrigin.param_names() |> is_list()
  end

  test "flags localhost origins in if config_env() == :prod block" do
    """
    import Config

    if config_env() == :prod do
      config :sample, SampleWeb.Endpoint,
        check_origin: ["https://example.com", "http://localhost:4000"]
    end
    """
    |> to_source_file("config/runtime.exs")
    |> run_check(LocalhostInProdCheckOrigin)
    |> assert_issue(fn issue ->
      assert issue.trigger == "http://localhost:4000"
      assert issue.line_no == 4
    end)
  end

  test "flags localhost in config/prod.exs including 127.0.0.1, interpolated port, and ++" do
    """
    import Config

    config :sample, SampleWeb.Endpoint,
      check_origin: ["https://example.com", "http://127.0.0.1:4000"] ++ ["http://localhost:\#{port}"]
    """
    |> to_source_file("config/prod.exs")
    |> run_check(LocalhostInProdCheckOrigin)
    |> assert_issues(2)
  end

  test "flags localhost in case config_env() and reversed :prod == Mix.env()" do
    """
    import Config

    case config_env() do
      :prod ->
        config :sample, SampleWeb.Endpoint, check_origin: "https://localhost:4001"

      :dev ->
        config :sample, SampleWeb.Endpoint, check_origin: ["http://localhost:4000"]
    end

    if :prod == Mix.env() do
      config :sample, SampleWeb.Endpoint, check_origin: ["//localhost:4000"]
    end
    """
    |> to_source_file("config/runtime.exs")
    |> run_check(LocalhostInProdCheckOrigin)
    |> assert_issues(2)
  end

  test "does not flag non-prod configs, else branches, or non-localhost prod origins" do
    """
    import Config

    if config_env() == :prod do
      config :sample, SampleWeb.Endpoint,
        check_origin: ["https://example.com", "https://localhost.example.com", "https://\#{host}"]

      config :sample, SampleWeb.OtherEndpoint, check_origin: false
    else
      config :sample, SampleWeb.Endpoint,
        check_origin: ["http://localhost:4000"]
    end

    if config_env() == :dev do
      config :sample, SampleWeb.Endpoint,
        check_origin: ["http://localhost:4000"]
    end

    case System.get_env("MODE") do
      "prod" ->
        config :sample, SampleWeb.Endpoint, check_origin: false
    end
    """
    |> to_source_file("config/runtime.exs")
    |> run_check(LocalhostInProdCheckOrigin)
    |> refute_issues()
  end

  test "does not flag config/dev.exs" do
    """
    import Config

    config :sample, SampleWeb.Endpoint,
      check_origin: ["http://localhost:4000"]
    """
    |> to_source_file("config/dev.exs")
    |> run_check(LocalhostInProdCheckOrigin)
    |> refute_issues()
  end
end
