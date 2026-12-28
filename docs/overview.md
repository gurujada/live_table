# LiveTable Overview

LiveTable turns an Ecto query into a table or a grid of cards in a Phoenix LiveView, with search,
filters, sorting, pagination and exports. The state lives in the URL, so a filtered view can be
bookmarked, shared and reloaded.

![LiveTable Demo](https://github.com/gurujada/live_table/blob/master/demo.gif?raw=true)

[Live Demo (1M+ records)](https://livetable.gurujada.com) | [Advanced Demo](https://josaa.gurujada.com) | [Advanced Demo Source](https://github.com/ChivukulaVirinchi/college-app)

## What it does

- **Filters**: checkboxes, numeric ranges, selects with fixed or searched options, and
  [transformers](api/transformers.md), which can change the whole query
- **Text search** across several columns, including joined ones
- **Sorting** by one column, or by several with Shift and click
- **Pagination** with page buttons, or infinite scroll for cards
- **[Exports](api/exports.md)** to CSV and PDF, with the table's search, filters and sort applied
- **[Bulk actions](api/bulk-actions.md)** on chosen rows, or on every matching row
- **[Live rows](api/live-rows.md)**: open tables update when data changes
- **[Your own UI](custom-components.md)**: replace single controls, or whole sections

## How it works

You describe the table in your LiveView; LiveTable builds and runs the query.

1. **Data**: a schema, or a function that returns an Ecto query for joins and aggregates
2. **Configuration**: `fields/0`, `filters/0` and `table_options/0`
3. **Rendering**: `<.live_table>` in your template

### One schema

```elixir
defmodule YourAppWeb.ProductLive.Index do
  use YourAppWeb, :live_view
  use LiveTable.LiveResource, schema: YourApp.Product

  def fields do
    [
      # Sorted by id unless you set another default_sort, so keep it, hidden or not
      id: %{label: "ID", sortable: true, hidden: true},
      name: %{label: "Product Name", sortable: true, searchable: true},
      price: %{label: "Price", sortable: true},
      stock: %{label: "Stock", sortable: true}
    ]
  end
end
```

### Your own query

```elixir
defmodule YourAppWeb.SalesReportLive.Index do
  use YourAppWeb, :live_view
  use LiveTable.LiveResource

  def mount(_params, _session, socket) do
    {:ok, assign(socket, :data_provider, {YourApp.Reports, :sales_summary, []})}
  end

  def fields do
    [
      id: %{label: "ID", sortable: true, hidden: true},
      name: %{label: "Product", sortable: true, searchable: true},
      units_sold: %{
        label: "Units",
        sortable: true,
        # Not a column of the base table, so LiveTable needs the expression to sort by it
        computed: dynamic([order_items: oi], sum(oi.quantity))
      }
    ]
  end
end
```

```elixir
def sales_summary do
  from p in Product,
    left_join: oi in OrderItem, on: oi.product_id == p.id, as: :order_items,
    group_by: p.id,
    select: %{id: p.id, name: p.name, units_sold: sum(oi.quantity)}
end
```

## When not to use it

- A short list that needs no sorting, search or pages
- Data that isn't rows of one query, such as a dashboard of unrelated figures
- Values that change many times a second

## Dependencies

- Phoenix LiveView 1.2+ and Ecto 3.13+
- [Sutra UI](https://github.com/gurujada/sutra_ui) (optional, recommended) for the controls. Without
  it, [write your own components](custom-components.md).
- Tailwind CSS (recommended). LiveTable's markup uses its classes.
- [typst](https://hex.pm/packages/typst) (optional) for PDF exports

## Where to go next

- [Installation](installation.md) and [Quick Start](quick-start.md)
- [Fields](api/fields.md), [Filters](api/filters.md) and [Table Options](api/table-options.md)
- [Simple Tables](examples/simple-table.md) and [Complex Queries](examples/complex-queries.md)
- [Configuration](configuration.md) and [Troubleshooting](troubleshooting.md)
