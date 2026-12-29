if Code.ensure_loaded?(Igniter.Mix.Task) do
  defmodule Mix.Tasks.LiveTable.Gen.Live do
    @moduledoc """
    Generates LiveView files with interactive data tables.

    ## Usage

        $ mix live_table.gen.live Context Schema table_name field:type ...

    Example:

        $ mix live_table.gen.live Accounts User users name:string email:string

    ## Requirements

    This task requires the `:igniter` dependency:

        {:igniter, "~> 0.7", only: [:dev, :test], runtime: false}

    For manual setup, generate with `mix phx.gen.live` and wire LiveTable manually.
    """

    use Igniter.Mix.Task

    @shortdoc "Generates LiveView files with LiveTable integration"

    @impl Igniter.Mix.Task
    def info(_argv, _composing_task) do
      %Igniter.Mix.Task.Info{
        group: :live_table,
        example: "mix live_table.gen.live Accounts User users name:string email:string",
        positional: [:context, :schema, :table],
        schema: []
      }
    end

    @impl Igniter.Mix.Task
    def igniter(igniter) do
      argv = igniter.args.argv

      case parse_args(argv) do
        {:ok, context, schema, table, fields} ->
          web_dir = "lib/#{Igniter.Project.Application.app_name(igniter)}_web"
          core_components = Path.join(web_dir, "components/core_components.ex")
          had_core_components? = File.exists?(core_components)
          web = File.read(web_dir <> ".ex")

          Mix.Task.run("phx.gen.live", argv)

          live_dir = Path.join(web_dir, "live/#{Macro.underscore(schema)}_live")
          index = Path.join(live_dir, "index.ex")
          scoped? = File.exists?(index) and File.read!(index) =~ "current_scope"
          rewrite(index, &adapt_index/1)

          # Without CoreComponents, as with Sutra UI, Phoenix writes the file again, imports it in
          # the web module and uses its `<.list>`.
          if not had_core_components? do
            File.rm(core_components)
            with {:ok, content} <- web, do: File.write!(web_dir <> ".ex", content)
            rewrite(Path.join(live_dir, "show.ex"), &adapt_show/1)
          end

          all_fields = [{:id, :id} | fields]
          igniter = %{igniter | assigns: Map.put(igniter.assigns, :yes_to_all?, true)}

          igniter
          |> enhance_index_live(context, schema, table, all_fields)
          |> Igniter.add_notice("LiveTable resource generated successfully!")
          |> Igniter.add_notice("Next steps:")
          |> Igniter.add_notice("1. Run migrations: mix ecto.migrate")
          |> Igniter.add_notice("2. Start your server and visit the generated routes")
          |> warn_of_scope(scoped?)

        {:error, reason} ->
          Igniter.add_issue(igniter, reason)
      end
    end

    defp warn_of_scope(igniter, false), do: igniter

    defp warn_of_scope(igniter, true) do
      Igniter.add_warning(igniter, """
      The table lists every row, not only those of the current scope. Give it a query for the scope:
      https://hexdocs.pm/live_table/transformers.html#scoping-rows-to-the-current-user
      """)
    end

    defp rewrite(path, fun) do
      if File.exists?(path), do: File.write!(path, path |> File.read!() |> fun.())
    end

    @doc false
    # LiveTable loads the rows, a page at a time, into its own stream.
    def adapt_index(source) do
      source =
        source
        |> String.replace(~r/\n\s*\|> stream\(:\w+, list_\w+\(.*\)\)/, "")
        |> String.replace(~r/stream_delete\(socket, :\w+, /, "stream_delete(socket, :resources, ")

      if length(Regex.scan(~r/\blist_\w+\(/, String.replace(source, ~r/\.list_\w+\(/, ""))) == 1,
        do: String.replace(source, ~r/\n  defp list_\w+\(.*\) do\n.*\n  end\n/, ""),
        else: source
    end

    @doc false
    def adapt_show(source) do
      source
      |> String.replace("<.list>", ~s(<dl class="mt-6 divide-y text-sm">))
      |> String.replace("</.list>", "</dl>")
      |> String.replace(
        ~r/<:item title="(.*?)">(.*?)<\/:item>/,
        ~s(<div class="flex gap-4 py-3"><dt class="w-40 font-medium">\\1</dt><dd>\\2</dd></div>)
      )
    end

    defp parse_args(argv) when length(argv) < 3 do
      {:error, "Expected at least 3 arguments: Context Schema table_name [field:type ...]"}
    end

    defp parse_args([context, schema, table | field_specs]) do
      fields = parse_field_specs(field_specs)
      {:ok, context, schema, table, fields}
    end

    defp parse_field_specs(specs) do
      Enum.map(specs, fn spec ->
        case String.split(spec, ":", parts: 2) do
          [name, type] -> {String.to_atom(name), parse_field_type(type)}
          [name] -> {String.to_atom(name), :string}
        end
      end)
    end

    defp parse_field_type(type_string) do
      case String.split(type_string, ":") do
        [base_type | _] -> String.to_atom(base_type)
        [] -> :string
      end
    end

    defp enhance_index_live(igniter, context, schema, table, fields) do
      app = Igniter.Project.Application.app_name(igniter)
      app_module = app |> to_string() |> Macro.camelize() |> String.to_atom()
      schema_module = Module.concat([app_module, String.to_atom(context), String.to_atom(schema)])
      web_module = :"#{app_module}Web"
      index_module = Module.concat([web_module, :"#{schema}Live", :Index])
      app_name = app |> to_string() |> Macro.underscore()
      schema_underscore = schema |> to_string() |> Macro.underscore()
      index_path = "lib/#{app_name}_web/live/#{schema_underscore}_live/index.ex"

      igniter
      |> Igniter.include_existing_file(index_path)
      |> then(fn igniter ->
        case Igniter.Project.Module.find_and_update_module(igniter, index_module, fn zipper ->
               with {:ok, zipper} <- add_live_resource_use(zipper, schema_module),
                    {:ok, zipper} <- add_fields_function(zipper, fields),
                    {:ok, zipper} <- add_filters_function(zipper, fields),
                    {:ok, zipper} <- replace_render_function(zipper, schema_underscore, table) do
                 {:ok, zipper}
               end
             end) do
          {:ok, igniter} ->
            igniter

          {:error, igniter} ->
            Igniter.add_warning(
              igniter,
              "Could not find or update module #{inspect(index_module)}"
            )
        end
      end)
    end

    defp add_live_resource_use(zipper, schema_module) do
      use_statement = "use LiveTable.LiveResource, schema: #{inspect(schema_module)}"
      {:ok, ast} = Code.string_to_quoted(use_statement)

      case find_liveview_use_statement(zipper) do
        {:ok, liveview_use_zipper} ->
          updated_zipper =
            liveview_use_zipper
            |> Sourceror.Zipper.insert_right(ast)
            |> Sourceror.Zipper.up()

          {:ok, updated_zipper}

        :error ->
          {:ok, Sourceror.Zipper.insert_child(zipper, ast)}
      end
    end

    defp find_liveview_use_statement(zipper) do
      case Sourceror.Zipper.search_pattern(zipper, "use __, :live_view") do
        nil -> :error
        z -> {:ok, z}
      end
    end

    defp add_fields_function(zipper, fields) do
      fields_code = generate_fields_code(fields)

      case Igniter.Code.Function.move_to_def(zipper, :fields, 0) do
        {:ok, func_zipper} ->
          {:ok, ast} = Code.string_to_quoted(fields_code)
          {:ok, Sourceror.Zipper.replace(func_zipper, ast)}

        :error ->
          {:ok, ast} = Code.string_to_quoted(fields_code)
          insert_after_last_impl(zipper, ast)
      end
    end

    defp insert_after_last_impl(zipper, ast) do
      case find_last_impl_function(zipper) do
        {:ok, impl_zipper} ->
          {:ok, Sourceror.Zipper.insert_right(impl_zipper, ast)}

        :error ->
          {:ok, Igniter.Code.Common.add_code(zipper, ast)}
      end
    end

    defp add_filters_function(zipper, fields) do
      filters_code = generate_filters_code(fields)

      case Igniter.Code.Function.move_to_def(zipper, :filters, 0) do
        {:ok, func_zipper} ->
          {:ok, ast} = Code.string_to_quoted(filters_code)
          {:ok, Sourceror.Zipper.replace(func_zipper, ast)}

        :error ->
          case Igniter.Code.Function.move_to_def(zipper, :fields, 0) do
            {:ok, fields_zipper} ->
              {:ok, ast} = Code.string_to_quoted(filters_code)
              {:ok, Sourceror.Zipper.insert_right(fields_zipper, ast)}

            :error ->
              {:ok, ast} = Code.string_to_quoted(filters_code)
              insert_after_last_impl(zipper, ast)
          end
      end
    end

    defp find_last_impl_function(zipper) do
      {_final_zipper, last_impl} =
        zipper
        |> Sourceror.Zipper.traverse(nil, fn node, acc ->
          case node do
            %Sourceror.Zipper{node: {:def, meta, _}} ->
              if Keyword.get(meta, :impl) == true do
                {node, node}
              else
                {node, acc}
              end

            _ ->
              {node, acc}
          end
        end)

      case last_impl do
        nil -> :error
        zipper -> {:ok, zipper}
      end
    end

    defp generate_fields_code(fields) do
      field_entries =
        fields
        |> Enum.map(&generate_field_entry/1)
        |> Enum.join(",\n")

      """
      def fields do
        [
      #{field_entries}
        ]
      end
      """
    end

    defp generate_field_entry({name, type}) do
      label = name |> to_string() |> Phoenix.Naming.humanize()

      opts =
        case type do
          :string -> "%{label: \"#{label}\", sortable: true, searchable: true}"
          :text -> "%{label: \"#{label}\", searchable: true}"
          :boolean -> "%{label: \"#{label}\"}"
          :id -> "%{label: \"#{label}\", sortable: true}"
          t when t in [:integer, :float, :decimal] -> "%{label: \"#{label}\", sortable: true}"
          _ -> "%{label: \"#{label}\"}"
        end

      "      #{name}: #{opts}"
    end

    defp generate_filters_code(fields) do
      filter_entries =
        fields
        |> Enum.reject(fn {name, _} -> name in [:id, :inserted_at, :updated_at] end)
        |> Enum.map(&generate_filter_entry/1)
        |> Enum.reject(&is_nil/1)

      build_filters_function(filter_entries)
    end

    defp build_filters_function([]) do
      """
      def filters do
        [
          # Add custom filters here
        ]
      end
      """
    end

    defp build_filters_function(filter_entries) do
      entries = Enum.join(filter_entries, ",\n      ")

      """
      def filters do
        [
          #{entries}
        ]
      end
      """
    end

    defp generate_filter_entry({name, :boolean}) do
      label = name |> to_string() |> Phoenix.Naming.humanize()

      ~s"""
      #{name}_filter: Boolean.new(:#{name}, "#{name}_filter", %{
        label: "#{label}",
        condition: dynamic([r], r.#{name} == true)
      })
      """
      |> String.trim()
    end

    defp generate_filter_entry({name, type}) when type in [:integer, :float, :decimal] do
      label = name |> to_string() |> Phoenix.Naming.humanize()

      ~s"""
      #{name}_range: Range.new(:#{name}, "#{name}_range", %{
        label: "#{label} Range",
        min: 0,
        max: 1000
      })
      """
      |> String.trim()
    end

    defp generate_filter_entry(_), do: nil

    defp replace_render_function(zipper, schema_underscore, table) do
      schema_humanized = Phoenix.Naming.humanize(schema_underscore)

      render_code = """
        ~H\"\"\"
        <Layouts.app flash={@flash}>
          <.header>
            Listing #{schema_humanized}s
            <:actions>
              <.button variant="primary" navigate={~p"/#{table}/new"}>
                <svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" class="size-4" aria-hidden="true"><path d="M5 12h14"/><path d="M12 5v14"/></svg> New #{schema_humanized}
              </.button>
            </:actions>
          </.header>

          <.live_table
            fields={fields()}
            filters={filters()}
            options={@options}
            streams={@streams}
          />
        </Layouts.app>
        \"\"\"
      """

      case Igniter.Code.Function.move_to_def(zipper, :render, 1) do
        {:ok, func_zipper} ->
          {:ok, ast} = Code.string_to_quoted(render_code)
          {:ok, Sourceror.Zipper.replace(func_zipper, ast)}

        :error ->
          case find_last_use_or_alias(zipper) do
            {:ok, use_alias_zipper} ->
              {:ok, ast} = Code.string_to_quoted(render_code)
              {:ok, Sourceror.Zipper.insert_right(use_alias_zipper, ast)}

            :error ->
              {:ok, ast} = Code.string_to_quoted(render_code)
              {:ok, Igniter.Code.Common.add_code(zipper, ast)}
          end
      end
    end

    defp find_last_use_or_alias(zipper) do
      {_final_zipper, last_use_or_alias} =
        zipper
        |> Sourceror.Zipper.traverse(nil, fn node, acc ->
          case node do
            %Sourceror.Zipper{node: {:use, _, _}} -> {node, node}
            %Sourceror.Zipper{node: {:alias, _, _}} -> {node, node}
            _ -> {node, acc}
          end
        end)

      case last_use_or_alias do
        nil -> :error
        zipper -> {:ok, zipper}
      end
    end
  end
else
  defmodule Mix.Tasks.LiveTable.Gen.Live do
    @moduledoc """
    Generates LiveView files with interactive data tables.

    Requires the `:igniter` dependency. Add to your mix.exs:

        {:igniter, "~> 0.7", only: [:dev, :test], runtime: false}

    Then run `mix deps.get` and retry.

    Or generate with `mix phx.gen.live` and wire LiveTable manually.
    """

    use Mix.Task

    @shortdoc "Generates LiveView files with LiveTable (requires :igniter)"

    @impl Mix.Task
    def run(_argv) do
      Mix.raise("""
      mix live_table.gen.live requires the :igniter dependency.

      Add to your mix.exs:

          {:igniter, "~> 0.7", only: [:dev, :test], runtime: false}

      Then run:

          mix deps.get
          mix live_table.gen.live Context Schema table_name field:type

      Or generate with `mix phx.gen.live` and wire LiveTable manually.
      """)
    end
  end
end
