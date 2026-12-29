if Code.ensure_loaded?(Igniter.Mix.Task) do
  defmodule Mix.Tasks.LiveTable.Install do
    @moduledoc """
    Installs and configures LiveTable in your Phoenix application.

    Adds `:sutra_ui`, the recommended UI components. Run `mix deps.get` and
    `mix sutra_ui.install` afterwards: it sets up their CSS and JavaScript hooks. To use your own components instead, remove it and
    see the Custom Components guide.

    Adds `:typst` for PDF exports. Remove it if you don't need PDF.

    ## Usage

        $ mix live_table.install

    Adds `LiveTable.ExportPlug` to your router, which serves the table's exports.

    ## Requirements

    This task requires the `:igniter` dependency:

        {:igniter, "~> 0.7", only: [:dev, :test], runtime: false}

    For manual installation without Igniter, see:
    https://hexdocs.pm/live_table/installation.html
    """

    use Igniter.Mix.Task

    @shortdoc "Installs and configures LiveTable in your Phoenix application"

    @impl Igniter.Mix.Task
    def info(_argv, _composing_task) do
      %Igniter.Mix.Task.Info{
        group: :live_table,
        example: "mix live_table.install"
      }
    end

    @impl Igniter.Mix.Task
    def igniter(igniter) do
      app_name = Igniter.Project.Module.module_name_prefix(igniter)

      igniter
      |> configure_live_table(app_name)
      |> add_dep({:sutra_ui, "~> 0.5.0"}, "Sutra UI")
      |> add_dep({:typst, "~> 0.5.0"}, "Typst (PDF exports)")
      |> add_export_route()
      |> add_tailwind_source()
      |> add_notices()
    end

    defp configure_live_table(igniter, app_module) do
      if Igniter.Project.Config.configures_root_key?(igniter, "config/config.exs", :live_table) do
        igniter
      else
        repo = Module.concat([app_module, "Repo"])

        config = """
        config :live_table, repo: #{inspect(repo)}
        """

        igniter
        |> Igniter.include_or_create_file("config/config.exs", "import Config\n")
        |> Igniter.update_file("config/config.exs", fn source ->
          content = Rewrite.Source.get(source, :content)

          if Regex.match?(~r/config\s+:live_table\b/, content) do
            source
          else
            Rewrite.Source.update(source, :content, content <> "\n" <> config <> "\n")
          end
        end)
      end
    end

    defp add_dep(igniter, dep, name) do
      Igniter.Project.Deps.add_dep(igniter, dep, on_exists: :skip, yes?: true)
    rescue
      _ ->
        Igniter.add_warning(
          igniter,
          "Could not add #{name}. Please add #{inspect(dep)} manually."
        )
    end

    @tailwind_source ~s(@source "../../deps/live_table/lib";)

    # Tailwind only generates classes from the paths it scans, and LiveTable's markup
    # lives in deps/.
    defp add_tailwind_source(igniter) do
      path = "assets/css/app.css"

      if Igniter.exists?(igniter, path) do
        igniter
        |> Igniter.include_existing_file(path)
        |> Igniter.update_file(path, fn source ->
          content = Rewrite.Source.get(source, :content)

          cond do
            String.contains?(content, "deps/live_table") ->
              source

            content =~ ~r/@import "tailwindcss"[^;]*;/ ->
              updated =
                String.replace(
                  content,
                  ~r/@import "tailwindcss"[^;]*;/,
                  "\\0\n#{@tailwind_source}",
                  global: false
                )

              Rewrite.Source.update(source, :content, updated)

            true ->
              Rewrite.Source.update(source, :content, @tailwind_source <> "\n" <> content)
          end
        end)
      else
        Igniter.add_notice(
          igniter,
          "Add #{@tailwind_source} to your Tailwind CSS file so it generates LiveTable's classes."
        )
      end
    end

    # Outside any pipeline: the link is authorised by the encrypted token it carries.
    defp add_export_route(igniter) do
      {igniter, router} = Igniter.Libs.Phoenix.select_router(igniter)

      if router && !export_route?(igniter, router) do
        Igniter.Libs.Phoenix.add_scope(
          igniter,
          "/",
          ~s(forward "/live_table/exports", LiveTable.ExportPlug),
          router: router
        )
      else
        igniter
      end
    end

    defp export_route?(igniter, router) do
      case Igniter.Project.Module.find_module(igniter, router) do
        {:ok, {_igniter, source, _zipper}} ->
          source |> Rewrite.Source.get(:content) |> String.contains?("LiveTable.ExportPlug")

        _ ->
          false
      end
    end

    defp add_notices(igniter) do
      igniter
      |> Igniter.add_notice("LiveTable has been successfully configured!")
      |> Igniter.add_notice("")
      |> Igniter.add_notice("Next steps:")
      |> Igniter.add_notice(
        "1. Set up Sutra UI, its CSS and its JavaScript hooks: mix deps.get && mix sutra_ui.install"
      )
      |> Igniter.add_notice(
        "   (or remove :sutra_ui and use your own components, see the Custom Components guide)"
      )
      |> Igniter.add_notice("2. Restart your Phoenix server")
      |> Igniter.add_notice("3. Create your first LiveTable by following the Quick Start guide")
    end
  end
else
  defmodule Mix.Tasks.LiveTable.Install do
    @moduledoc """
    Installs and configures LiveTable in your Phoenix application.

    Requires the `:igniter` dependency. Add to your mix.exs:

        {:igniter, "~> 0.7", only: [:dev, :test], runtime: false}

    Then run `mix deps.get` and retry.

    For manual installation, see: https://hexdocs.pm/live_table/installation.html
    """

    use Mix.Task

    @shortdoc "Installs and configures LiveTable (requires :igniter)"

    @impl Mix.Task
    def run(_argv) do
      Mix.raise("""
      mix live_table.install requires the :igniter dependency.

      Add to your mix.exs:

          {:igniter, "~> 0.7", only: [:dev, :test], runtime: false}

      Then run:

          mix deps.get
          mix live_table.install

      Or configure manually: https://hexdocs.pm/live_table/installation.html
      """)
    end
  end
end
