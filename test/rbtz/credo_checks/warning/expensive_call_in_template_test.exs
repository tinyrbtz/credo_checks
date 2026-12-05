defmodule Rbtz.CredoChecks.Warning.ExpensiveCallInTemplateTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.ExpensiveCallInTemplate

  test "exposes metadata from `use Credo.Check`" do
    assert ExpensiveCallInTemplate.id() |> is_binary()
    assert ExpensiveCallInTemplate.category() |> is_atom()
    assert ExpensiveCallInTemplate.base_priority() |> is_atom()
    assert ExpensiveCallInTemplate.explanations()[:check] |> is_binary()
    assert ExpensiveCallInTemplate.param_defaults() |> is_list()
    assert ExpensiveCallInTemplate.param_names() |> is_list()
  end

  defp run(source, params \\ []) do
    source
    |> to_source_file()
    |> run_check(ExpensiveCallInTemplate, params)
  end

  test "flags a Repo call in a template" do
    ~S'''
    defmodule MyAppWeb.TeamLive do
      def render(assigns) do
        ~H"""
        <h1>{@team.name}</h1>
        <p>{length(MyApp.Repo.preload(@team, :users).users)} members</p>
        """
      end
    end
    '''
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 5
      assert issue.trigger == "MyApp.Repo.preload"
      assert issue.message =~ "every render"
    end)
  end

  test "flags Req calls, attribute values, and EEx tags" do
    ~S'''
    defmodule MyAppWeb.TeamLive do
      def render(assigns) do
        ~H"""
        <img src={Req.get!(@url).body} />
        <%= for user <- Repo.all(@query) do %>
          <p>{user.name}</p>
        <% end %>
        """
      end
    end
    '''
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [4, 5]
    end)
  end

  test "flags configured modules" do
    ~S'''
    defmodule MyAppWeb.TeamLive do
      def render(assigns) do
        ~H"""
        <p>{MyApp.Accounts.count_users(@team)}</p>
        """
      end
    end
    '''
    |> run(modules: ["Accounts"])
    |> assert_issue(fn issue -> assert issue.trigger == "MyApp.Accounts.count_users" end)
  end

  test "does not flag assigns, other modules, or code outside templates" do
    ~S'''
    defmodule MyAppWeb.TeamLive do
      def mount(_params, _session, socket) do
        {:ok, assign(socket, users: MyApp.Repo.all(MyApp.User))}
      end

      def render(assigns) do
        ~H"""
        <p :for={user <- @users}>{user.name} {MyApp.Repository.name()}</p>
        <p>{@repo.name} {Request.id()} {MyApp.Repo.Config}</p>
        """
      end
    end
    '''
    |> run()
    |> refute_issues()
  end
end
