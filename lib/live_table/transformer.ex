# New module
defmodule LiveTable.Transformer do
  @moduledoc """
  Transformers provide complete control over query modification in LiveTable.

  Unlike simple filters that add WHERE conditions, transformers receive the full
  Ecto query and can perform any operations: joins, aggregations, subqueries,
  GROUP BY, ORDER BY overrides, and complex transformations.

  ## Why Transformers?

  Use one for:

  - Complex multi-table filtering that can't be expressed with simple conditions
  - Dynamic sorting based on user input
  - Aggregations and computed metrics
  - Any custom query logic

  ## Basic Usage

      def filters do
        [
          sales_filter: Transformer.new("sales_filter", %{
            query_transformer: &apply_sales_filter/2
          })
        ]
      end

      defp apply_sales_filter(query, filter_data) do
        case filter_data do
          %{"min_sales" => min} when min != "" ->
            from p in query,
              join: s in Sale, on: s.product_id == p.id,
              group_by: p.id,
              having: sum(s.amount) >= ^String.to_integer(min)
          _ ->
            query
        end
      end

  ## Transformer Function Signature

  Transformer functions receive two arguments and must return a query:

      def my_transformer(query, filter_data) do
        # query: The current Ecto query
        # filter_data: Map of applied filter data from URL/form
        # Returns: Modified Ecto query
        query
      end

  ## Configuration Options

  - `:render` - Function component for the filter bar. Gets `@key`, `@label` and `@value`, the applied
    data. Without it the transformer shows nothing there.
  - `:label` - Passed to `:render`.
  - `:query_transformer` - Required. Function or `{module, function}` tuple.
    - Function: `&my_function/2` or `fn query, data -> query end`
    - MFA: `{MyApp.Filters, :transform_query}`

  ## State Management

  The state is in the URL, so anyone can change it: never use it for permissions. Scope the data
  provider instead. To read the applied data in a template:

      case @options["filters"][:my_transformer] do
        nil -> nil
        transformer -> transformer.options.applied_data["field"]
      end

  ## See Also

  - [Transformers API Reference](transformers.html) - Complete documentation with examples
  - [Complex Queries Guide](complex-queries.html) - Joins and aggregates
  """

  defstruct [:key, :options]

  @doc false
  def new(key, options) do
    %__MODULE__{key: key, options: options}
  end

  @doc false
  def render(assigns) do
    applied_data =
      case Map.get(assigns.applied_filters, assigns.key) do
        %__MODULE__{options: %{applied_data: data}} -> data
        _ -> Map.get(assigns.filter.options, :applied_data, %{})
      end

    render_assigns = %{
      key: assigns.filter.key,
      label: Map.get(assigns.filter.options, :label),
      value: applied_data
    }

    case Map.get(assigns.filter.options, :render) do
      render when is_function(render, 1) -> render.(render_assigns)
      # A transformer can be driven by your own controls or links instead.
      nil -> ""
    end
  end

  @doc false
  # This gets the full query, not dynamic conditions
  def apply(query, %__MODULE__{options: %{query_transformer: transformer}} = filter) do
    filter_data = Map.get(filter.options, :applied_data, %{})

    case transformer do
      {module, function} -> apply(module, function, [query, filter_data])
      transformer when is_function(transformer, 2) -> transformer.(query, filter_data)
      _ -> query
    end
  end
end
