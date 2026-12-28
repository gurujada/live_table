# Complex Query Examples

Tables over your own queries, with joins, aggregates and computed values.

## Order Report

One row per order, with its customer, its shipping method and the number of items.

```elixir
# lib/your_app_web/live/order_report_live/index.ex
defmodule YourAppWeb.OrderReportLive.Index do
  use YourAppWeb, :live_view
  use LiveTable.LiveResource

  def mount(_params, _session, socket) do
    {:ok, assign(socket, :data_provider, {YourApp.Reports, :order_details, []})}
  end

  def fields do
    [
      # Keys that aren't columns of the base table (orders) need `computed` to be sortable
      order_id: %{label: "Order #", sortable: true, computed: dynamic([o], o.id)},
      customer_name: %{
        label: "Customer",
        sortable: true,
        computed: dynamic([customers: c], fragment("? || ' ' || ?", c.first_name, c.last_name))
      },
      # `assoc` makes a joined column both sortable and searchable
      customer_email: %{
        label: "Email",
        sortable: true,
        searchable: true,
        assoc: {:customers, :email}
      },
      product_count: %{
        label: "Items",
        sortable: true,
        computed: dynamic([order_items: oi], count(oi.id))
      },
      total_amount: %{label: "Total", sortable: true, renderer: &render_currency/1},
      shipping_method: %{label: "Shipping", sortable: true, assoc: {:shipping, :name}},
      status: %{label: "Status", sortable: true},
      inserted_at: %{label: "Date", sortable: true, renderer: &render_date/1}
    ]
  end

  def filters do
    [
      status: Select.new({:orders, :status}, "status", %{
        label: "Order Status",
        options: [
          %{label: "Pending", value: "pending"},
          %{label: "Shipped", value: "shipped"},
          %{label: "Delivered", value: "delivered"}
        ]
      }),
      order_value: Range.new(:total_amount, "order_value", %{
        label: "Order Value",
        min: 0,
        max: 10_000,
        step: 100
      }),
      recent_orders: Boolean.new(:inserted_at, "recent", %{
        label: "Last 30 Days",
        condition: dynamic([o], o.inserted_at >= ago(30, "day"))
      })
    ]
  end

  def table_options do
    %{sorting: %{default_sort: [inserted_at: :desc]}}
  end

  defp render_currency(amount) do
    assigns = %{amount: amount}
    ~H"""
    <span class="font-mono">${Decimal.round(@amount, 2)}</span>
    """
  end

  defp render_date(date), do: Calendar.strftime(date, "%b %d, %Y")
end
```

```elixir
# lib/your_app/reports.ex
defmodule YourApp.Reports do
  import Ecto.Query

  def order_details do
    from o in YourApp.Order,
      as: :orders,
      join: c in YourApp.Customer, on: o.customer_id == c.id, as: :customers,
      join: s in YourApp.ShippingMethod, on: o.shipping_method_id == s.id, as: :shipping,
      left_join: oi in YourApp.OrderItem, on: oi.order_id == o.id, as: :order_items,
      group_by: [o.id, c.id, s.id],
      select: %{
        id: o.id,
        order_id: o.id,
        customer_name: fragment("? || ' ' || ?", c.first_name, c.last_name),
        customer_email: c.email,
        product_count: count(oi.id),
        total_amount: o.total_amount,
        shipping_method: s.name,
        status: o.status,
        inserted_at: o.inserted_at
      }
  end
end
```

## Product Sales

The period comes from the route's parameters and goes to the data provider as an argument. The filter on
revenue is a transformer, because WHERE can't use an aggregate.

```elixir
# lib/your_app_web/live/product_sales_live/index.ex
defmodule YourAppWeb.ProductSalesLive.Index do
  use YourAppWeb, :live_view
  use LiveTable.LiveResource

  def mount(params, _session, socket) do
    days = String.to_integer(params["period"] || "30")
    {:ok, assign(socket, :data_provider, {YourApp.Analytics, :product_sales, [days]})}
  end

  def fields do
    [
      # Search uses the base table's column, so the key is `name`, not `product_name`
      name: %{label: "Product", sortable: true, searchable: true},
      category_name: %{label: "Category", sortable: true, assoc: {:categories, :name}},
      units_sold: %{
        label: "Units Sold",
        sortable: true,
        computed: dynamic([sales: s], coalesce(sum(s.quantity), 0))
      },
      revenue: %{
        label: "Revenue",
        sortable: true,
        computed: dynamic([sales: s], coalesce(sum(s.quantity * s.unit_price), 0))
      },
      # No `computed`, so it is shown but not sortable
      margin: %{label: "Margin %"}
    ]
  end

  def filters do
    [
      category: Select.new({:categories, :name}, "category", %{
        label: "Category",
        options_source: {YourApp.Catalog, :search_categories, []}
      }),
      min_revenue: Transformer.new("min_revenue", %{
        label: "Minimum revenue",
        render: &min_revenue_input/1,
        query_transformer: &min_revenue/2
      })
    ]
  end

  def table_options do
    %{sorting: %{default_sort: [revenue: :desc]}}
  end

  defp min_revenue_input(assigns) do
    ~H"""
    <label for="min-revenue">{@label}</label>
    <input
      id="min-revenue"
      type="number"
      name={"filters[#{@key}][amount]"}
      value={@value["amount"]}
      phx-debounce="300"
    />
    """
  end

  defp min_revenue(query, %{"amount" => amount}) when amount != "" do
    from [sales: s] in query,
      having: coalesce(sum(s.quantity * s.unit_price), 0) >= ^String.to_integer(amount)
  end

  defp min_revenue(query, _data), do: query
end
```

```elixir
# lib/your_app/analytics.ex
defmodule YourApp.Analytics do
  import Ecto.Query

  def product_sales(days) do
    # Only the items of recent orders. Joining a second "many" table here would count each item
    # several times; use a subquery for it.
    sales =
      from oi in YourApp.OrderItem,
        join: o in YourApp.Order, on: oi.order_id == o.id,
        where: o.inserted_at >= ago(^days, "day")

    from p in YourApp.Product,
      join: c in YourApp.Category, on: p.category_id == c.id, as: :categories,
      left_join: s in subquery(sales), on: s.product_id == p.id, as: :sales,
      group_by: [p.id, c.id],
      select: %{
        id: p.id,
        name: p.name,
        category_name: c.name,
        units_sold: coalesce(sum(s.quantity), 0),
        revenue: coalesce(sum(s.quantity * s.unit_price), 0),
        margin: fragment("round((? - ?) * 100 / nullif(?, 0), 1)", p.price, p.cost_price, p.price)
      }
  end
end
```

```elixir
# lib/your_app/catalog.ex
def search_categories(text) do
  from(c in YourApp.Category,
    where: ilike(c.name, ^"%#{text}%"),
    select: {c.name, c.name},
    limit: 10
  )
  |> YourApp.Repo.all()
end
```

## Rules

- Select the base table's primary key, once per row. If each row is an item of an order, start from the
  item.
- A key that isn't a column of the base table needs `assoc:` or `computed:` to be sorted, and `assoc:` to be
  searched. Both need the binding named with `as:`.
- Filter conditions go into WHERE. To filter on an aggregate, use a [Transformer](../api/transformers.md) with
  `having`.
- Sums and divisions of `:decimal` columns give a `Decimal`. Format it with `Decimal.round/2` and compare
  it with `Decimal.compare/2`, not `>`.
- An aggregate over a `left_join` can be `nil`. Use `coalesce`, or give the field an `empty_text`.
