defmodule LiveTable.LiveResource do
  @moduledoc """
  Makes a LiveView a table.

      use LiveTable.LiveResource, schema: MyApp.Product

  With `:schema`, the table lists that schema. Without it, assign a query in `mount/3`:
  `assign(socket, :data_provider, {MyApp.Orders, :list_orders, []})`.

  Define these in the LiveView; each has an empty default:

  - `fields/0` - the columns. See [Fields](fields.html)
  - `filters/0` - see [Filters](filters.html)
  - `table_options/0` - see [Table Options](table-options.html)
  - `actions/0` - buttons for each row
  - `bulk_actions/0` - see [Bulk Actions](bulk-actions.html)

  It defines `<.live_table>`, `handle_params/3` and the table's events, and imports `Ecto.Query`.
  To run code when the URL changes, attach a hook: see [Configuration](configuration.html#lifecycle-hooks).
  """
  alias LiveTable.{
    Filter,
    Join,
    Paginate,
    Sorting,
    Helpers,
    TableComponent,
    TableConfig,
    Transformer
  }

  defmacro __using__(opts) do
    # Fail at compile time when there is neither Sutra UI nor a configured components module.
    LiveTable.Components.impl()

    quote do
      import Ecto.Query
      import Sorting
      import Paginate
      import Join
      import Filter
      import Transformer
      import LiveTable.Debug, only: [debug_pipeline: 2]

      use Helpers,
        schema: unquote(opts[:schema]),
        table_options: TableConfig.get_table_options(table_options())

      use TableComponent, table_options: TableConfig.get_table_options(table_options())

      alias LiveTable.{Boolean, Select, Range, Custom, Transformer}

      @resource_opts unquote(opts)
      @repo Application.compile_env(:live_table, :repo)

      def fields, do: []
      def filters, do: []
      def actions, do: []
      def bulk_actions, do: []

      def table_options(), do: %{}

      defoverridable fields: 0, filters: 0, table_options: 0, actions: 0, bulk_actions: 0

      defp list_resources(fields, options, {module, function, args} = _data_provider)
           when is_atom(function) do
        {regular_filters, transformers, debug_mode} = prepare_query_context(options)
        search_mode = get_search_mode()

        apply(module, function, args)
        |> join_associations(regular_filters)
        |> apply_filters(regular_filters, fields, search_mode)
        |> maybe_sort(fields, options["sort"]["sort_params"], options["sort"]["sortable?"])
        |> apply_transformers(transformers)
        |> maybe_paginate(options["pagination"], options["pagination"]["paginate?"])
        |> debug_pipeline(debug_mode)
      end

      defp list_resources(fields, options, schema) do
        {regular_filters, transformers, debug_mode} = prepare_query_context(options)
        search_mode = get_search_mode()

        schema
        |> from(as: :resource)
        |> join_associations(regular_filters)
        |> select_columns(fields)
        |> apply_filters(regular_filters, fields, search_mode)
        |> maybe_sort(fields, options["sort"]["sort_params"], options["sort"]["sortable?"])
        |> apply_transformers(transformers)
        |> maybe_paginate(options["pagination"], options["pagination"]["paginate?"])
        |> debug_pipeline(debug_mode)
      end

      defp get_search_mode do
        TableConfig.get_search_mode(TableConfig.get_table_options(table_options()), @repo)
      end

      # Returns the page's rows, whether another page follows, and the rows' primary key.
      defp stream_resources(fields, options, data_source) do
        query = list_resources(fields, options, data_source || @resource_opts[:schema])
        rows = @repo.all(query)
        key = primary_key(query)

        case options["pagination"] do
          %{"paginate?" => true, "per_page" => per_page} ->
            {rows, overflow} = Enum.split(rows, String.to_integer(per_page))
            {rows, overflow != [], key}

          _ ->
            {rows, nil, key}
        end
      end

      defp prepare_query_context(options) do
        debug_mode = Map.get(TableConfig.get_table_options(table_options()), :debug, :off)

        {regular_filters, transformers} =
          Map.get(options, "filters", nil)
          |> separate_filters_and_transformers()

        {regular_filters, transformers, debug_mode}
      end

      defp separate_filters_and_transformers(filters) when is_map(filters) do
        {transformers, regular_filters} =
          filters
          |> Enum.split_with(fn {_, filter} ->
            match?(%LiveTable.Transformer{}, filter)
          end)

        {Map.new(regular_filters), Map.new(transformers)}
      end

      defp separate_filters_and_transformers(nil), do: {%{}, %{}}

      defp apply_transformers(query, transformers) do
        Enum.reduce(transformers, query, fn {_key, transformer}, acc ->
          LiveTable.Transformer.apply(acc, transformer)
        end)
      end
    end
  end
end
