# Installation

This guide walks you through setting up LiveTable in your Phoenix application.

## Prerequisites

- **Elixir** 1.20 or later
- **Phoenix** 1.8+ with LiveView 1.2+
- **Ecto** 3.13+
- **Tailwind CSS** (recommended, but not required)

## Quick Installation

### Step 1: Add the dependencies

```elixir
# mix.exs
def deps do
  [
    {:live_table, "~> 0.5.0"},
    # for the installer and the generator
    {:igniter, "~> 0.7", only: [:dev, :test], runtime: false}
  ]
end
```

### Step 2: Run the installers

```bash
mix deps.get
mix live_table.install
mix deps.get              # what it added
mix sutra_ui.install
```

`mix live_table.install`:
- Adds LiveTable configuration to `config/config.exs`
- Adds [Sutra UI](https://github.com/gurujada/sutra_ui), the recommended UI components
- Adds [`typst`](https://hex.pm/packages/typst) for PDF exports (remove it if you don't need PDF)
- Adds the exports route to your router (`forward "/live_table/exports", LiveTable.ExportPlug`)
- Adds `@source "../../deps/live_table/lib";` to `assets/css/app.css`, so Tailwind generates the classes LiveTable's markup uses

`mix sutra_ui.install` sets up Sutra UI's CSS, adds its JavaScript hooks to `app.js`, and prints what
is left to do. A new Phoenix 1.8 app also ships daisyUI, which clashes with Sutra UI: see
[Sutra UI's installation guide](https://hexdocs.pm/sutra_ui/installation.html).

To use your own components instead, remove `sutra_ui` from your deps and follow [Custom Components](custom-components.md).

### Step 3: Restart your server

```bash
mix phx.server
```

See the [Quick Start](quick-start.md) to create your first table.

---

## Manual Configuration

If the installer doesn't work for your project structure, add `{:sutra_ui, "~> 0.5.0"}` to your deps
and run `mix sutra_ui.install` (or configure [your own components](custom-components.md)). Then add to
`config/config.exs`:

```elixir
config :live_table, repo: YourApp.Repo
```

and add the exports route to your router, outside any `scope` that pipes through `:browser`:

```elixir
forward "/live_table/exports", LiveTable.ExportPlug
```

and let Tailwind scan LiveTable's markup, in `assets/css/app.css` after `@import "tailwindcss"`:

```css
@source "../../deps/live_table/lib";
```

---

## PDF Exports (Typst)

CSV exports need nothing else. PDF export uses the [`typst`](https://hex.pm/packages/typst) package, an optional dependency
that `mix live_table.install` adds. It ships precompiled, so there is nothing to install on the
server. Without it, the PDF option isn't shown, even if `formats` lists `:pdf`:

```elixir
{:typst, "~> 0.5.0"}
```

---

## Verification

Test your installation with a minimal table:

```elixir
# lib/your_app_web/live/test_live.ex
defmodule YourAppWeb.TestLive do
  use YourAppWeb, :live_view
  use LiveTable.LiveResource, schema: YourApp.User

  def fields do
    [
      id: %{label: "ID", sortable: true},
      email: %{label: "Email", sortable: true, searchable: true}
    ]
  end

  def render(assigns) do
    ~H"""
    <.live_table fields={fields()} filters={filters()} options={@options} streams={@streams} />
    """
  end
end
```

```elixir
# router.ex
live "/test", TestLive
```

Visit `/test`.

---

## Troubleshooting

### Exports failing

- Check that your router has `forward "/live_table/exports", LiveTable.ExportPlug`
- For PDF, check that `{:typst, "~> 0.5.0"}` is in your deps
- See [Exports](api/exports.md#troubleshooting)

### "Unknown column" errors

- Field keys must match your schema field names exactly
- For custom queries, field keys must match your `select` clause keys

See the [Troubleshooting Guide](troubleshooting.md).

---

## Next Steps

- [Quick Start](quick-start.md) - Build your first table
- [Fields API](api/fields.md) - Field configuration options
- [Filters API](api/filters.md) - Add filtering to your tables
- [Table Options](api/table-options.md) - Pagination, exports, debug mode
