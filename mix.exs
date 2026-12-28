defmodule LiveTable.MixProject do
  use Mix.Project

  @version "0.5.0"
  @source_url "https://github.com/gurujada/live_table"

  def project do
    [
      app: :live_table,
      version: @version,
      elixir: "~> 1.20",
      elixirc_paths: elixirc_paths(Mix.env()),
      compilers: [:phoenix_live_view] ++ Mix.compilers(),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      package: package(),
      description:
        "A powerful LiveView component for creating dynamic, interactive tables with features like sorting, filtering, pagination, and export capabilities.",
      docs: docs()
    ]
  end

  def application do
    [extra_applications: [:logger]] ++ application(Mix.env())
  end

  # The test repo and endpoint live in test/support; the library itself starts nothing.
  defp application(:test), do: [mod: {LiveTable.TestApplication, []}]
  defp application(_), do: []

  defp deps do
    [
      {:phoenix_live_view, "~> 1.2"},
      {:phoenix_html, "~> 4.3"},
      {:ecto, "~> 3.13"},
      {:nimble_csv, "~> 1.3"},
      {:postgrex, ">= 0.0.0", only: [:dev, :test]},
      {:igniter, "~> 0.7", optional: true},
      {:ex_doc, "~> 0.39", only: :dev, runtime: false},
      {:ecto_sql, "~> 3.13", only: [:dev, :test]},
      # Until 0.5.0 is on Hex; then {:sutra_ui, "~> 0.5.0", optional: true}
      {:sutra_ui, "~> 0.5.0", github: "gurujada/sutra_ui", branch: "master", optional: true},
      {:typst, "~> 0.4.4 or ~> 0.5.0", optional: true},
      {:lazy_html, ">= 0.1.0", only: :test}
    ]
  end

  defp package do
    [
      maintainers: ["Chivukula Virinchi"],
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url,
        "Docs" => "https://hexdocs.pm/live_table"
      },
      files:
        ~w(lib cheatsheets .formatter.exs mix.exs README.md LICENSE CHANGELOG.md usage_rules.md SKILL.md docs/skill)
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp docs do
    [
      main: "readme",
      name: "LiveTable",
      source_url: @source_url,
      homepage_url: @source_url,
      source_ref: "v#{@version}",
      extras: [
        "README.md",
        "LICENSE",
        "usage_rules.md",
        # Getting Started
        "docs/overview.md",
        "docs/installation.md",
        "docs/quick-start.md",
        # Configuration
        "docs/configuration.md",
        "docs/custom-components.md",
        # API Reference
        "docs/api/fields.md",
        "docs/api/filters.md",
        "docs/api/transformers.md",
        "docs/api/exports.md",
        "docs/api/live-rows.md",
        "docs/api/bulk-actions.md",
        "docs/api/table-options.md",
        # Generators
        "docs/generators/live_table.install.md",
        "docs/generators/live_table.gen.live.md",
        # Examples
        "docs/examples/simple-table.md",
        "docs/examples/complex-queries.md",
        # Support
        "docs/troubleshooting.md",
        # Cheatsheets
        "cheatsheets/live-table.cheatmd",
        "cheatsheets/filters-cheatsheet.cheatmd"
      ],
      groups_for_extras: [
        "Getting Started": [
          "docs/overview.md",
          "docs/installation.md",
          "docs/quick-start.md"
        ],
        Configuration: [
          "docs/configuration.md",
          "docs/custom-components.md"
        ],
        "API Reference": [
          "docs/api/fields.md",
          "docs/api/filters.md",
          "docs/api/transformers.md",
          "docs/api/exports.md",
          "docs/api/live-rows.md",
          "docs/api/bulk-actions.md",
          "docs/api/table-options.md"
        ],
        Generators: [
          "docs/generators/live_table.install.md",
          "docs/generators/live_table.gen.live.md"
        ],
        Examples: [
          "docs/examples/simple-table.md",
          "docs/examples/complex-queries.md"
        ],
        Support: [
          "docs/troubleshooting.md",
          "usage_rules.md"
        ],
        Cheatsheets: [
          "cheatsheets/live-table.cheatmd",
          "cheatsheets/filters-cheatsheet.cheatmd"
        ]
      ],
      groups_for_modules: [
        "Filter Types": [
          LiveTable.Boolean,
          LiveTable.Range,
          LiveTable.Select,
          LiveTable.Transformer
        ]
      ],
      before_closing_head_tag: &docs_before_closing_head_tag/1,
      before_closing_body_tag: &docs_before_closing_body_tag/1
    ]
  end

  defp docs_before_closing_head_tag(:html) do
    """
    <meta name="description" content="LiveTable - A powerful Phoenix LiveView component library for building dynamic, interactive data tables with real-time updates.">
    <meta name="keywords" content="phoenix, liveview, elixir, table, datatable, pagination, filtering, sorting">
    <style>
      .logo { max-height: 60px; }
      .sidebar-search { margin-bottom: 1rem; }
    </style>
    """
  end

  defp docs_before_closing_head_tag(_), do: ""

  defp docs_before_closing_body_tag(:html) do
    """
    <script>
      // Add copy-to-clipboard functionality for code blocks
      document.addEventListener('DOMContentLoaded', function() {
        const codeBlocks = document.querySelectorAll('pre code');
        codeBlocks.forEach(function(block) {
          const button = document.createElement('button');
          button.className = 'copy-button';
          button.textContent = 'Copy';
          button.onclick = function() {
            navigator.clipboard.writeText(block.textContent);
            button.textContent = 'Copied!';
            setTimeout(() => button.textContent = 'Copy', 2000);
          };
          block.parentNode.insertBefore(button, block);
        });
      });
    </script>
    """
  end

  defp docs_before_closing_body_tag(_), do: ""
end
