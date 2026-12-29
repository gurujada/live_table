# Configuration

Options can be set at three levels. Each one overrides the one before.

## Configuration Hierarchy

1. **LiveTable Defaults** - Built-in sensible defaults
2. **Application-wide Configuration** - Set in your `config.exs`
3. **Per-table Configuration** - Override specific tables via `table_options/0`

## Application-wide Configuration

Configure LiveTable globally in your `config/config.exs`:

```elixir
config :live_table,
  repo: YourApp.Repo,
  defaults: %{
    pagination: %{
      enabled: true,
      sizes: [10, 25, 50]
    },
    sorting: %{
      enabled: true,
      default_sort: [id: :asc]
    },
    exports: %{
      enabled: true,
      formats: [:csv, :pdf]
    },
    search: %{
      enabled: true,
      debounce: 300,
      placeholder: "Search...",
      mode: :auto
    },
    mode: :table,
    use_streams: true
  }
```

### Required Configuration

- **`repo`** - Your application's Ecto repository

### Optional Configuration

- **`defaults`** - Override default table options
- **`components`** - The module that renders search, page size, export, empty state and filter widgets.
  Defaults to `LiveTable.Components.Sutra` when Sutra UI is installed. See [Custom Components](custom-components.md).

## Per-table Configuration

Override settings for specific tables by implementing `table_options/0`:

```elixir
defmodule YourAppWeb.ProductLive.Index do
  use YourAppWeb, :live_view
  use LiveTable.LiveResource, schema: YourApp.Product

  def table_options do
    %{
      pagination: %{
        enabled: true,
        sizes: [5, 15, 30],
        default_size: 15
      },
      sorting: %{
        default_sort: [name: :asc]
      },
      exports: %{
        enabled: false  # Disable exports for this table
      },
      mode: :table
    }
  end
end
```

## Configuration Options

### Pagination Options

Control how pagination behaves in your tables:

```elixir
pagination: %{
  enabled: true,           # Enable/disable pagination
  mode: :buttons,          # or :infinite_scroll (card mode only)
  sizes: [10, 25, 50],     # Available page size options
  default_size: 10,        # Default page size
  max_per_page: 50         # Maximum allowed records per page
}
```

**Options:**
- `enabled` (boolean) - Enable or disable pagination entirely
- `mode` (atom) - `:buttons`, or `:infinite_scroll` for cards. See [Infinite Scroll](api/table-options.md#infinite-scroll)
- `sizes` (list) - Available page size options
- `default_size` (integer) - Default number of records per page. Make it one of `sizes`
- `max_per_page` (integer) - Maximum allowed records per page (caps user requests)

**Examples:**

```elixir
# Disable pagination (show all records)
pagination: %{enabled: false}

# Custom page sizes with max limit
pagination: %{
  enabled: true,
  sizes: [5, 15, 30],
  default_size: 15,
  max_per_page: 30
}
```

### Sorting Options

Configure sorting behavior and defaults:

```elixir
sorting: %{
  enabled: true,                    # Enable/disable sorting
  default_sort: [id: :asc]         # Default sort order
}
```

**Options:**
- `enabled` (boolean) - Enable or disable sorting
- `default_sort` (keyword list) - Default sort columns and directions. Only fields in `fields/0` with `sortable: true` count; others are ignored

**Examples:**

```elixir
# Default sort order
sorting: %{
  default_sort: [name: :asc]
}

# Disable sorting entirely
sorting: %{
  enabled: false
}
```

### Export Options

Control export functionality:

```elixir
exports: %{
  enabled: true,                        # Enable/disable exports
  formats: [:csv, :pdf]                # Available export formats
}
```

**Options:**
- `enabled` (boolean) - Enable or disable exports
- `formats` (list) - Available formats (`:csv`, `:pdf`, or both)

**Examples:**

```elixir
# CSV only
exports: %{
  enabled: true,
  formats: [:csv]
}

# Disable exports
exports: %{
  enabled: false
}
```

### Search Options

Configure the global search behavior:

```elixir
search: %{
  enabled: true,                   # Enable/disable search
  debounce: 300,                  # Debounce time in milliseconds
  placeholder: "Search...",       # Search input placeholder text
  mode: :auto                     # :auto (default), :ilike, :like_lower
}
```

**Options:**
- `enabled` (boolean) - Enable or disable global search
- `debounce` (integer) - Delay before search executes (milliseconds)
- `placeholder` (string) - Search input placeholder text
- `mode` (atom) - Search mode:
  - `:auto` (default) - Automatically detects database adapter and chooses the best mode
  - `:ilike` - Uses PostgreSQL's native ILIKE operator (fastest on PG)
  - `:like_lower` - Uses portable lower() function (works on all databases including SQLite, MySQL, etc.)

### Filter Display Options

Control how filters are displayed in the table:

```elixir
max_filters: 3  # Show up to 3 filters directly, hide if more than 3 behind "Show Filters" button
```

**Options:**
- `max_filters` (integer) - Maximum number of filters to show directly before hiding behind a toggle button. Default is 3.

**Examples:**

```elixir
# Show all filters always (no toggle button)
max_filters: 999

# Hide all filters behind toggle button
max_filters: 0
```

When a table has more filters than `max_filters`, the filters are hidden by default and users can click "Show Filters" to reveal them. The toggle shows how many filters are applied, so a filtered table says so even with its filters hidden. Search isn't counted, since its box is always visible, and neither is a filter that narrows nothing, such as a range at its default span.

### View Mode Options

Configure table display modes:

```elixir
mode: :table  # or :card
```

**Table Mode:**

```elixir
mode: :table
```

**Card Mode:**

```elixir
mode: :card,
card_component: &product_card/1
```

### Streams vs Assigns

LiveTable supports two data handling modes controlled by `use_streams`:

```elixir
# Default: Use Phoenix LiveView streams (recommended)
use_streams: true   # Default

# Alternative: Use traditional assigns
use_streams: false
```

**When `use_streams: true` (default):**
- Uses Phoenix LiveView streams for efficient DOM updates
- Pass `streams={@streams}` to the live_table component
- Better performance with large datasets and real-time updates

**When `use_streams: false`:**
- Uses traditional assigns for data
- Pass `streams={@resources}` to the live_table component
- Infinite scroll always uses streams, whatever this says

**Template usage:**

```elixir
# With streams (default)
<.live_table
  fields={fields()}
  filters={filters()}
  options={@options}
  streams={@streams}
/>

# With assigns
<.live_table
  fields={fields()}
  filters={filters()}
  options={@options}
  streams={@resources}
/>
```

### Actions Assign

Row actions are configured as an optional component assign, not a field. Accepted shapes:

- `[]` (default): No actions.
- Keyword list of 1-arity function components: `[edit: &edit_action/1, delete: &delete_action/1]`.
- Map with label and items: `%{label: "Actions", items: [edit: &edit_action/1, delete: &delete_action/1]}`.

Each action must be a 1-arity function component. It receives `@record`, `@context`, `@nonce` and `@table_id`.

Example action components and usage:

```elixir
# In your LiveView module

def actions do
  %{
    label: "Actions",
    items: [
      edit: &edit_action/1,
      delete: &delete_action/1
    ]
  }
end

defp edit_action(assigns) do
  ~H"""
  <.link navigate={~p"/products/#{@record.id}/edit"} class="text-blue-600 hover:text-blue-800 text-sm">
    Edit
  </.link>
  """
end

defp delete_action(assigns) do
  ~H"""
  <button phx-click="delete" phx-value-id={@record.id} class="text-red-600 hover:text-red-800 text-sm">
    Delete
  </button>
  """
end
```

Pass the actions assign to the component:

```elixir
<.live_table
  fields={fields()}
  filters={filters()}
  options={@options}
  streams={@streams}
  actions={actions()}
/>
```

Notes:
- Use the `actions` assign for row-level actions (view/edit/delete). For per-cell interactive elements, prefer a field renderer with `&function/2`.
- When using the keyword list form, a default label is applied in the UI; use the map form to customize the visible label.

### Custom Components

To change individual controls or filter widgets (search, page size, export menu, empty state, Boolean, Range, Select),
configure a components module. See [Custom Components](custom-components.md).

To replace whole sections, point `table_options/0` at your own components. They receive the table's assigns.

```elixir
# Override entire sections
def table_options do
  %{
    custom_header: {MyApp.CustomComponents, :header},
    custom_controls: {MyApp.CustomComponents, :controls},
    custom_content: {MyApp.CustomComponents, :content},
    custom_footer: {MyApp.CustomComponents, :footer}
  }
end
```

**Available customizations:**
- `custom_header` - Replace the entire header section (search, filters, controls)
- `custom_controls` - Replace only the header controls bar (search, per-page, filter toggle)
- `custom_content` - Replace the table/card content area
- `custom_footer` - Replace the footer section (pagination)

Note: When `custom_header` is provided, it replaces the full header. In that case `custom_controls` is ignored.

### Example: a custom header

The header sends its inputs to LiveTable with `phx-change="sort"`. Their names decide what they set:

| Input name | Sets |
|---|---|
| `search` | the text search |
| `per_page` | the page size |
| `filters[name]`, `"true"` or `"false"` | a Boolean filter |
| `filters[name][min]` and `filters[name][max]` | a Range filter |
| `filters[name][id][]` | a Select filter |
| `filters[name][field]` | a Transformer's data |

`name` is the filter's name in `filters/0`.

```elixir
def table_options do
  %{custom_header: {YourAppWeb.CollegeLive.Header, :header}}
end

def filters do
  [
    public: Boolean.new(:public, "public", %{
      label: "Public",
      condition: dynamic([c], c.public == true)
    }),
    rank: Transformer.new("rank", %{query_transformer: &rank_filter/2}),
    sort_mode: Transformer.new("sort_mode", %{query_transformer: &sort_query/2})
  ]
end
```

```elixir
defmodule YourAppWeb.CollegeLive.Header do
  use Phoenix.Component

  def header(assigns) do
    ~H"""
    <.form for={%{}} id="college-controls" phx-change="sort">
      <input
        type="text"
        name="search"
        value={@options["filters"]["search"]}
        placeholder="Search by name"
        phx-debounce={@table_options.search.debounce}
      />

      <input
        type="number"
        name="filters[rank][value]"
        value={applied(@options, :rank, "value")}
        placeholder="Your rank"
        phx-debounce={@table_options.search.debounce}
      />

      <select name="filters[sort_mode][by]">
        {Phoenix.HTML.Form.options_for_select(
          [{"Default order", ""}, {"Name", "name"}, {"Ranking", "ranking"}],
          applied(@options, :sort_mode, "by")
        )}
      </select>

      <label :for={{name, %LiveTable.Boolean{options: options}} <- @filters}>
        <input type="hidden" name={"filters[#{name}]"} value="false" />
        <input
          type="checkbox"
          name={"filters[#{name}]"}
          value="true"
          checked={Map.has_key?(@options["filters"], name)}
        />
        {options.label}
      </label>

      <button :if={@active_filters > 0} type="button" phx-click="sort" phx-value-clear_filters="true">
        Clear {@active_filters} filters
      </button>
    </.form>
    """
  end

  # What is applied now, so the inputs show it after a reload
  defp applied(options, name, field) do
    case options["filters"][name] do
      nil -> nil
      transformer -> transformer.options.applied_data[field]
    end
  end
end
```

`phx-debounce` works on inputs, not on the form.

## Lifecycle Hooks

LiveTable owns the `handle_params/3` callback. If you need to run custom logic on URL changes, use Phoenix's `attach_hook/4` in your `mount/3`:

```elixir
defmodule YourAppWeb.ProductLive.Index do
  use YourAppWeb, :live_view
  use LiveTable.LiveResource, schema: YourApp.Product

  def mount(_params, _session, socket) do
    socket =
      attach_hook(socket, :my_params, :handle_params, fn params, _url, socket ->
        # Runs before LiveTable's handle_params
        {:cont, assign(socket, :tab, params["tab"] || "all")}
      end)

    {:ok, socket}
  end
end
```

The hook returns `{:cont, socket}` to continue to LiveTable's `handle_params`, or `{:halt, socket}` to skip it entirely. Multiple hooks run in attachment order.

LiveTable does **not** define `mount/3` — that callback is fully yours.

## Environment-specific Configuration

`defaults` in `dev.exs` or `prod.exs` replaces the whole map from `config.exs`. The two are not merged,
so repeat what you want to keep.

```elixir
# config/dev.exs
config :live_table,
  defaults: %{
    pagination: %{sizes: [5, 10], default_size: 5},  # Smaller pages in development
    exports: %{enabled: false}       # Disable exports in dev
  }

# config/prod.exs
config :live_table,
  defaults: %{
    pagination: %{sizes: [25, 50, 100], default_size: 25, max_per_page: 100},
    exports: %{enabled: true}
  }
```

## Exports

Exports are served by `LiveTable.ExportPlug`, which your router forwards to. There is no job
queue to configure. See [Exports](api/exports.md).

## Complete Configuration Reference

Every option with its built-in value:

```elixir
config :live_table,
  defaults: %{
    pagination: %{
      enabled: true,
      mode: :buttons,
      sizes: [10, 25, 50],
      default_size: 10,
      max_per_page: 50
    },
    sorting: %{
      enabled: true,
      default_sort: [id: :asc]
    },
    exports: %{
      enabled: true,
      formats: [:csv, :pdf]
    },
    search: %{
      enabled: true,
      debounce: 300,
      placeholder: "Search...",
      mode: :auto
    },
    max_filters: 3,
    mode: :table,
    use_streams: true,
    fixed_header: false,
    debug: :off
  }
```
