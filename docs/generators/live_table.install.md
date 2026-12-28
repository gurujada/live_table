# mix live_table.install

Installs and configures LiveTable in your Phoenix application.

## Usage

This task requires the optional `:igniter` dependency in your app:

```elixir
{:igniter, "~> 0.7", only: [:dev, :test], runtime: false}
```

```bash
mix live_table.install
```

## What It Does

The install generator automatically configures your Phoenix application:

### 1. Configuration (`config/config.exs`)

Adds LiveTable configuration with your Repo:

```elixir
config :live_table, repo: YourApp.Repo
```

### 2. Sutra UI

Adds `{:sutra_ui, "~> 0.5.0"}`, the recommended UI components, to your deps. To use your own
components, remove it and see [Custom Components](../custom-components.md).

### 3. Typst

Adds `{:typst, "~> 0.5.0"}` for PDF exports. Remove it if you don't need PDF; the PDF option
is then hidden.

### 4. Exports route

Adds the route that serves CSV and PDF exports to your router, outside the `:browser`
pipeline:

```elixir
scope "/" do
  forward "/live_table/exports", LiveTable.ExportPlug
end
```

### 5. Tailwind source

Adds this after `@import "tailwindcss"` in `assets/css/app.css`, so Tailwind generates the
classes LiveTable's markup uses:

```css
@source "../../deps/live_table/lib";
```

## After installing

### 1. Set up Sutra UI

```bash
mix sutra_ui.install
```

It sets up the CSS and the JavaScript hooks. If your app has daisyUI, which a new Phoenix 1.8 app
does, see [Sutra UI's installation guide](https://hexdocs.pm/sutra_ui/installation.html).

### 2. Restart Your Server

```bash
mix phx.server
```

## Options

| Option | Description |
|--------|-------------|
| `--yes` | Skip confirmation prompts |

## Troubleshooting

### Config or route not added

The installer creates `config/config.exs` if it is missing, and leaves it alone if it already has a `config :live_table` entry. If it cannot find your Phoenix router, it skips the exports route; add `forward "/live_table/exports", LiveTable.ExportPlug` manually.

## See Also

- [Installation Guide](../installation.md) - Full installation walkthrough
- [Quick Start](../quick-start.md) - Create your first table
- [mix live_table.gen.live](live_table.gen.live.md) - Generate LiveView with table
