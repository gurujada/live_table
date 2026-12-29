# LiveTable Usage Rules

Rules for coding agents that write LiveTable code. `SKILL.md` and `docs/skill` in this package go
further; read `SKILL.md` first.

## Setup

```elixir
# mix.exs
{:live_table, "~> 0.5.0"},
{:sutra_ui, "~> 0.5.0"},   # the UI components, or write your own: see Custom Components
{:typst, "~> 0.5.0"}       # only for PDF exports
```

```elixir
# config/config.exs
config :live_table, repo: YourApp.Repo
```

```elixir
# router.ex, outside any scope that pipes through :browser. Serves the exports.
forward "/live_table/exports", LiveTable.ExportPlug
```

`mix live_table.install` does all of this. It needs
`{:igniter, "~> 0.7", only: [:dev, :test], runtime: false}`.

After it, `mix deps.get` and then `mix sutra_ui.install`, which sets up Sutra UI's CSS and its JavaScript hooks. The controls don't work
without them. LiveTable's own hooks load by themselves.

## Two Patterns

| | Rows from one schema | Joins or computed values |
|---|---|---|
| LiveView | `use LiveTable.LiveResource, schema: YourApp.Product` | `use LiveTable.LiveResource`, no `schema:` |
| Query | none; LiveTable builds it | `assign(socket, :data_provider, {Module, :function, args})` in `mount/3` |
| Field keys | schema fields | keys of the query's `select` |

Never use `schema:` and `:data_provider` together.

### One schema

```elixir
defmodule YourAppWeb.ProductLive.Index do
  use YourAppWeb, :live_view
  use LiveTable.LiveResource, schema: YourApp.Product

  def fields do
    [
      id: %{label: "ID", sortable: true},
      name: %{label: "Name", sortable: true, searchable: true},
      price: %{label: "Price", sortable: true}
    ]
  end

  def filters do
    [
      in_stock: Boolean.new(:stock_quantity, "in_stock", %{
        label: "In Stock",
        condition: dynamic([p], p.stock_quantity > 0)
      })
    ]
  end
end
```

LiveTable selects only the keys in `fields/0` and the primary key. If a renderer, card or action
reads another column, add it with `hidden: true`.

### Data provider

```elixir
defmodule YourAppWeb.OrderReportLive.Index do
  use YourAppWeb, :live_view
  use LiveTable.LiveResource

  def mount(_params, _session, socket) do
    {:ok, assign(socket, :data_provider, {YourApp.Orders, :list_with_details, []})}
  end

  def fields do
    [
      order_id: %{label: "Order #", sortable: true, computed: dynamic([o], o.id)},
      customer_name: %{
        label: "Customer",
        sortable: true,
        searchable: true,
        assoc: {:customer, :name}
      },
      total_amount: %{label: "Total", sortable: true}
    ]
  end
end
```

```elixir
defmodule YourApp.Orders do
  import Ecto.Query
  alias YourApp.{Customer, Order}

  def list_with_details do
    from o in Order,
      join: c in Customer, on: o.customer_id == c.id, as: :customer,
      select: %{
        id: o.id,
        order_id: o.id,
        customer_name: c.name,
        total_amount: o.total_amount
      }
  end
end
```

- Return a query, not a list. LiveTable runs it.
- Select the root schema's primary key, unique per row. LiveTable raises without it. If each row is
  an order item, start the query from the order item.
- A key that isn't a column of the root table needs `assoc: {:binding, :column}` or `computed:` to be
  sortable, and `assoc:` to be searchable. Otherwise sorting or searching crashes.
- `assoc` needs a named binding (`as: :customer`).
- Scope to the current user with the provider's arguments, never with a filter. Filters come from
  the URL, so anyone can change them.

## Rendering

```heex
<.live_table
  fields={fields()}
  filters={filters()}
  options={@options}
  streams={@streams}
/>
```

Optional assigns:

- `actions={actions()}`: a button column.
- `bulk_actions={bulk_actions()}`: checkboxes, and actions on the chosen rows.
- `context={%{current_user: @current_user}}`: a map that cards, actions and field `component`s get as `@context`.
- `id`: default `"live-table"`.
- `nonce`: the page's CSP nonce.

`<.live_table>` belongs in a LiveView that uses `LiveTable.LiveResource`, which defines
`handle_params/3`. Don't write your own.

## Fields

```elixir
status: %{
  label: "Status",            # required
  sortable: true,
  searchable: true,
  hidden: false,              # hidden fields are still selected and exported
  renderer: &status/1,        # (value), or (value, record) with /2
  component: &status_badge/1, # assigns: @value, @record, @context, @nonce, @table_id
  empty_text: "N/A",          # shown for nil; without it the renderer gets nil
  computed: dynamic([p], p.price * p.quantity),
  assoc: {:binding, :column}
}
```

Use `renderer` or `component`, not both.

```elixir
defp status(value) do
  assigns = %{value: value}
  ~H"<span>{@value}</span>"
end
```

## Filters

`Boolean`, `Range`, `Select` and `Transformer` are aliased by `LiveTable.LiveResource`. A filter's name
in `filters/0` is its URL parameter.

```elixir
def filters do
  [
    active: Boolean.new(:active, "active", %{
      label: "Active",
      condition: dynamic([p], p.active == true)
    }),
    price: Range.new(:price, "price", %{label: "Price", min: 0, max: 1000}),
    category: Select.new({:category, :id}, "category", %{
      label: "Category",
      options: [%{label: "Books", value: 1}, %{label: "Toys", value: 2}]
    })
  ]
end
```

- `{:binding, :column}` filters a joined table. Without a binding of that name, LiveTable left-joins
  the association of that name.
- Range is for numbers. For dates, use a transformer.
- Select compares the column with the option's value: `value: 1`, or `value: [1, "a description"]`
  where the first item counts.
- Don't name a filter `search`. The search box uses that name.

### Transformers

A transformer gets the whole query and the data from its URL parameters, and returns a query. Use one
for joins, `group_by`, `having`, date ranges and custom sorting.

```elixir
min_sales: Transformer.new("min_sales", %{
  label: "Minimum sales",
  render: &min_sales_input/1,
  query_transformer: &apply_min_sales/2
})

defp min_sales_input(assigns) do
  ~H"""
  <label for="min-sales">{@label}</label>
  <input id="min-sales" type="number" name={"filters[#{@key}][min]"} value={@value["min"]} />
  """
end

defp apply_min_sales(query, %{"min" => min}) when min != "" do
  from p in query,
    join: s in YourApp.Sale, on: s.product_id == p.id,
    group_by: p.id,
    having: sum(s.amount) >= ^String.to_integer(min)
end

defp apply_min_sales(query, _data), do: query
```

Without `render:`, it shows nothing in the filter bar; your own controls set its data.

## Table Options

These are the defaults. Set only what you change.

```elixir
def table_options do
  %{
    pagination: %{enabled: true, mode: :buttons, sizes: [10, 25, 50], default_size: 10, max_per_page: 50},
    sorting: %{enabled: true, default_sort: [id: :asc]},
    search: %{enabled: true, debounce: 300, placeholder: "Search...", mode: :auto},
    exports: %{enabled: true, formats: [:csv, :pdf]},
    mode: :table,
    use_streams: true,
    fixed_header: false,
    max_filters: 3,
    debug: :off
  }
end
```

- `default_sort` keys must be in `fields/0` with `sortable: true`. Others are ignored.
- `use_streams: false` needs `streams={@resources}`.
- `debug: :query` or `:trace` prints the query, in dev only.
- `empty_state: &no_products/1` replaces the "No data" message.

### Cards and infinite scroll

```elixir
def table_options do
  %{
    mode: :card,
    card_component: &product_card/1,
    pagination: %{mode: :infinite_scroll, default_size: 20}
  }
end

defp product_card(assigns) do
  ~H"""
  <article class="rounded border p-4">{@record.name}</article>
  """
end
```

Infinite scroll needs card mode and always uses streams. Don't write a `load_more` handler.

## Actions

```elixir
def actions do
  %{label: "Actions", items: [edit: &edit_action/1]}
end

defp edit_action(assigns) do
  ~H"""
  <.link navigate={~p"/products/#{@record.id}/edit"}>Edit</.link>
  """
end
```

### Bulk actions

```elixir
def bulk_actions do
  [archive: %{label: "Archive", confirm: "Archive these products?", handler: &archive/2}]
end

defp archive(query, socket) do
  YourApp.Repo.update_all(query, set: [archived: true])
  put_flash(socket, :info, "Archived.")
end
```

The handler gets a query for the chosen rows and returns the socket.

## Live Updates

```elixir
# in mount/3
{:ok, LiveTable.subscribe(socket, YourApp.PubSub, "products")}

# wherever rows are created, updated or deleted
LiveTable.broadcast(YourApp.PubSub, "products", [product.id])
```

Don't fetch rows again in `handle_info/2`; the subscription does that.

## Generator

```bash
mix live_table.gen.live Products Product products name:string price:decimal
```

Runs `mix phx.gen.live` and puts a LiveTable in the index page. Needs `:igniter`.
