# Quick Start Guide

Note on styling: LiveTable renders its controls with [Sutra UI](https://github.com/gurujada/sutra_ui) by default. To use your own components, see [Custom Components](custom-components.md).

This guide assumes you've completed the [installation](installation.md).

## What We'll Build

We'll create a product catalog table for an e-commerce application with:
- Product listing with sorting and search
- Price range filtering
- Stock status filtering
- Export functionality

## Step 1: Create Your Schema

First, let's define a simple Product schema:

```elixir
# lib/your_app/catalog/product.ex
defmodule YourApp.Catalog.Product do
  use Ecto.Schema
  
  schema "products" do
    field :name, :string
    field :description, :string
    field :price, :decimal
    field :stock_quantity, :integer
    field :active, :boolean, default: true
    field :sku, :string
    
    timestamps()
  end
end
```

And its table, with `mix ecto.gen.migration create_products`:

```elixir
def change do
  create table(:products) do
    add :name, :string
    add :description, :string
    add :price, :decimal
    add :stock_quantity, :integer
    add :active, :boolean, default: true
    add :sku, :string

    timestamps()
  end
end
```

```bash
mix ecto.migrate
```

## Step 2: Create a Simple LiveView

Create your products listing LiveView for a single table:

```elixir
# lib/your_app_web/live/product_live/index.ex
defmodule YourAppWeb.ProductLive.Index do
  use YourAppWeb, :live_view
  use LiveTable.LiveResource, schema: YourApp.Catalog.Product
  
  # Define your table columns
  def fields do
    [
      id: %{
        label: "ID",
        sortable: true
      },
      name: %{
        label: "Product Name",
        sortable: true,
        searchable: true
      },
      sku: %{
        label: "SKU",
        sortable: true,
        searchable: true
      },
      price: %{
        label: "Price",
        sortable: true,
        renderer: &format_price/1
      },
      stock_quantity: %{
        label: "Stock",
        sortable: true
      },
      active: %{
        label: "Status",
        sortable: true,
        renderer: &format_status/1
      }
    ]
  end
  
  # Define your filters
  def filters do
    [
      # Boolean filter for active products
      active_only: Boolean.new(:active, "active", %{
        label: "Active Products Only",
        condition: dynamic([p], p.active == true)
      }),
      
      # Range filter for price
      price_range: Range.new(:price, "price_range", %{
        label: "Price Range",
        unit: "$",
        min: 0,
        max: 1000,
        step: 10
      }),
      
      # Boolean filter for low stock
      low_stock: Boolean.new(:stock_quantity, "low_stock", %{
        label: "Low Stock (< 10)",
        condition: dynamic([p], p.stock_quantity < 10)
      })
    ]
  end
  
  # Custom renderers for better display
  defp format_price(price) do
    assigns = %{price: price}
    ~H"""
    <span class="font-mono text-green-600">
      $<%= Decimal.round(@price, 2) %>
    </span>
    """
  end
  
  defp format_status(active) do
    assigns = %{active: active}
    ~H"""
    <span class={[
      "px-2 py-1 text-xs font-medium rounded-full",
      if(@active, do: "bg-green-100 text-green-700", else: "bg-red-100 text-red-700")
    ]}>
      <%= if @active, do: "Active", else: "Inactive" %>
    </span>
    """
  end
end
```

## Step 3: Create the Template

`lib/your_app_web/live/product_live/index.html.heex`:

```heex
<div class="px-4 py-6 sm:px-0">
  <div class="mb-6">
    <h1 class="text-2xl font-bold text-gray-900">Product Catalog</h1>
    <p class="mt-2 text-sm text-gray-600">
      Manage your product inventory with advanced filtering and search.
    </p>
  </div>

  <.live_table
    fields={fields()}
    filters={filters()}
    options={@options}
    streams={@streams}
    actions={actions()}
  />
</div>
```

## Step 4: Add Routes

Add the route to your router:

```elixir
# lib/your_app_web/router.ex
scope "/", YourAppWeb do
  pipe_through :browser
  
  live "/products", ProductLive.Index, :index
end
```

## Step 5: Seed Some Data

Create some sample data to test with:

```elixir
# priv/repo/seeds.exs
alias YourApp.Repo
alias YourApp.Catalog.Product

# Create products
products = [
  %Product{
    name: "iPhone 15 Pro",
    description: "Latest Apple smartphone",
    price: Decimal.new("999.99"),
    stock_quantity: 25,
    active: true,
    sku: "IPHONE15PRO"
  },
  %Product{
    name: "MacBook Air M2",
    description: "Apple laptop with M2 chip",
    price: Decimal.new("1199.99"),
    stock_quantity: 8,
    active: true,
    sku: "MACBOOKAIR"
  },
  %Product{
    name: "Wireless Mouse",
    description: "Ergonomic wireless mouse",
    price: Decimal.new("45.99"),
    stock_quantity: 50,
    active: true,
    sku: "WMOUSE01"
  },
  %Product{
    name: "USB Cable",
    description: "High-quality USB-C cable",
    price: Decimal.new("24.99"),
    stock_quantity: 3,
    active: true,
    sku: "USBCABLE"
  },
  %Product{
    name: "Discontinued Phone",
    description: "No longer available",
    price: Decimal.new("299.99"),
    stock_quantity: 0,
    active: false,
    sku: "OLDPHONE"
  }
]

Enum.each(products, &Repo.insert!/1)
```

Run the seeds:

```bash
mix run priv/repo/seeds.exs
```

## Step 6: Test Your Table

Start your server and visit your new table:

```bash
mix phx.server
```

Navigate to `http://localhost:4000/products` and you should see:

- Your products, with sortable headers. Hold Shift and click to sort by several columns.
- A search box, a page size picker and the filters
- An Export menu for CSV and PDF

## Advanced Example: Custom Query with Joins

For more complex scenarios, you can use custom queries:

```elixir
# lib/your_app_web/live/order_report_live/index.ex
defmodule YourAppWeb.OrderReportLive.Index do
  use YourAppWeb, :live_view
  use LiveTable.LiveResource

  def mount(_params, _session, socket) do
    # Assign your custom data provider function
    socket = assign(socket, :data_provider, {YourApp.Orders, :list_with_products, []})
    {:ok, socket}
  end

  def fields do
    [
      # The base table is order_items: each row is one item of an order.
      # Keys that aren't its columns need `assoc` (to sort and search) or `computed` (to sort).
      order_id: %{label: "Order #", sortable: true},
      # Reference the alias used in your custom query
      customer_email: %{
        label: "Customer",
        sortable: true,
        searchable: true,
        assoc: {:customers, :email}
      },
      total_amount: %{label: "Total", sortable: true, assoc: {:orders, :total_amount}},
      product_name: %{
        label: "Product", 
        sortable: true, 
        searchable: true,
        assoc: {:products, :name}
      },
      ordered_at: %{label: "Date", sortable: true, assoc: {:orders, :inserted_at}}
    ]
  end

  def filters do
    [
      status: Select.new({:orders, :status}, "status", %{
        label: "Order Status",
        options: [
          %{label: "Pending", value: ["pending"]},
          %{label: "Shipped", value: ["shipped"]},
          %{label: "Delivered", value: ["delivered"]}
        ]
      }),
      
      amount_range: Range.new({:orders, :total_amount}, "amount_range", %{
        label: "Order Amount",
        min: 0,
        max: 5000
      })
    ]
  end
end
```

And the corresponding context function:

```elixir
# lib/your_app/orders.ex
defmodule YourApp.Orders do
  import Ecto.Query

  def list_with_products do
    from oi in YourApp.OrderItem,
      join: o in YourApp.Order, on: oi.order_id == o.id, as: :orders,
      join: c in YourApp.Customer, on: o.customer_id == c.id, as: :customers,
      join: p in YourApp.Catalog.Product, on: oi.product_id == p.id, as: :products,
      select: %{
        # The base table's primary key, unique per row. LiveTable raises without it.
        id: oi.id,
        order_id: oi.order_id,
        customer_email: c.email,
        total_amount: o.total_amount,
        product_name: p.name,  # This field key must match your fields definition
        ordered_at: o.inserted_at
      }
  end
end
```

## What's Next?

### Customize the Appearance
```elixir
def table_options do
  %{
    pagination: %{
      sizes: [5, 10, 25, 50],
      default_size: 25
    },
    sorting: %{
      default_sort: [name: :asc]  # The field must be in fields/0 with sortable: true
    }
  }
end
```

**Note:** Default sort only applies to fields defined in `fields/0` with `sortable: true`; other keys are ignored.

### Override Header Controls

You can override just the header controls (search, per-page, filter toggle) without replacing the entire header.

```elixir
def table_options do
  %{
    custom_controls: {__MODULE__, :my_controls}
  }
end

def my_controls(assigns) do
  ~H"""
  <.form for={%{}} id="my-live-table-controls" phx-change="sort">
    <!-- your controls here -->
  </.form>
  """
end
```

Note: If you set `custom_header`, it replaces the whole header; `custom_controls` won’t be used.

### Add Custom Actions

Define actions as component assign items and pass them to `<.live_table>`.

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

# Each action is a 1-arity function component
# It receives `@record`, `@context`, `@nonce` and `@table_id`

defp edit_action(assigns) do
  ~H"""
  <.link 
    navigate={~p"/products/#{@record.id}"} 
    class="text-blue-600 hover:text-blue-800 text-sm"
  >
    Edit
  </.link>
  """
end

defp delete_action(assigns) do
  ~H"""
  <button 
    phx-click="delete" 
    phx-value-id={@record.id}
    class="text-red-600 hover:text-red-800 text-sm"
    data-confirm="Are you sure?"
  >
    Delete
  </button>
  """
end
```

And in your template, pass the actions:

```heex
<.live_table
  fields={fields()}
  filters={filters()}
  options={@options}
  streams={@streams}
  actions={actions()}
/>
```

### Enable Card View
```elixir
def table_options do
  %{
    mode: :card,
    card_component: &product_card/1
  }
end

defp product_card(assigns) do
  ~H"""
  <div class="bg-white rounded-lg shadow p-6">
    <h3 class="font-semibold text-lg"><%= @record.name %></h3>
    <p class="text-gray-600 text-sm"><%= @record.sku %></p>
    <div class="mt-4 flex justify-between items-center">
      <span class="text-lg font-bold text-green-600">
        $<%= @record.price %>
      </span>
      <span class="text-sm text-gray-500">
        Stock: <%= @record.stock_quantity %>
      </span>
    </div>
  </div>
  """
end
```

## Troubleshooting

**Table not showing data?**
- Check that your schema is correct
- Verify you have data in your database
- Ensure the LiveView is properly mounted

**Filters not working?**
- Verify filter field names match your schema
- Check dynamic query syntax in filter conditions

**Sorting not working on custom queries?**
- Make sure field keys in `fields/0` match the select keys in your query
- Keys that aren't columns of the base table need `assoc: {:alias_name, :field}` or `computed:`

**Styling looks wrong?**
- Ensure your Tailwind CSS build is processing LiveTable's lib directory
- With Sutra UI, run `mix sutra_ui.install`: it sets up the CSS and the JavaScript hooks. If your app still has daisyUI, remove it: see [Sutra UI's guide](https://hexdocs.pm/sutra_ui/installation.html)
- Without Sutra UI, see [Custom Components](custom-components.md#styling-the-rest-of-the-table)

## Learn More

- [Field Configuration](api/fields.md) - Learn about all field options
- [Filter Types](api/filters.md) - Explore Boolean, Range, and Select filters
- [Table Configuration](api/table-options.md) - Customize table behavior
- [Bulk Actions](api/bulk-actions.md) and [Live Rows](api/live-rows.md)
- [Complex Queries](examples/complex-queries.md) - Joins and aggregates
