# Transformers API Reference

A transformer is a filter that gets the whole query and returns a new one. Use it for what a WHERE
condition can't do: joins, `group_by`, `having`, date ranges, custom sorting. Like other filters, its
state is in the URL.

```elixir
def filters do
  [
    min_sales: Transformer.new("min_sales", %{
      label: "Minimum sales",
      render: &min_sales_input/1,
      query_transformer: &apply_min_sales/2
    })
  ]
end

defp min_sales_input(assigns) do
  ~H"""
  <label for="min-sales">{@label}</label>
  <input
    id="min-sales"
    type="number"
    name={"filters[#{@key}][min]"}
    value={@value["min"]}
    phx-debounce="300"
  />
  """
end

defp apply_min_sales(query, %{"min" => min}) when min != "" do
  from p in query,
    join: s in Sale, on: s.product_id == p.id,
    group_by: p.id,
    having: sum(s.amount) >= ^String.to_integer(min)
end

defp apply_min_sales(query, _data), do: query
```

## Options

- `query_transformer` (required) - `fn query, data -> query end`, a capture, or `{Module, :function}`
- `render` - a function component for the filter bar
- `label` - passed to `render`

### `query_transformer`

It runs only when the URL has data for the transformer (`filters[name][...]`, where `name` is its name in
`filters/0`). `data` is that map, with string keys and string values. It must always return a query.

Transformers run after the filters, the search and the sort. Each one receives the query returned by the
one before it. Don't rely on them running in the order they are defined.

> #### The data comes from the URL {: .warning}
>
> Anyone can change it or leave it out. Never read a role or a permission from it. Scope the rows in
> the data provider instead, as below.

### `render`

It receives `@key` (the string passed to `Transformer.new/2`), `@label` and `@value` (the applied data, `%{}` at
first). Name its inputs `filters[#{@key}][field]`, and use the filter's name in `filters/0` as its `key`.

Without `render`, the transformer shows nothing in the filter bar. That suits one driven by your own
[header](../configuration.md#example-a-custom-header) or by links:

```heex
<.link patch={~p"/products?#{%{filters: %{min_sales: %{min: 100}}}}"}>Best sellers</.link>
```

## Scoping Rows to the Current User

This isn't a transformer's job. Pass the user to the data provider:

```elixir
def mount(_params, _session, socket) do
  user = socket.assigns.current_scope.user
  {:ok, assign(socket, :data_provider, {MyApp.Catalog, :list_products, [user]})}
end
```

```elixir
def list_products(%User{role: :admin}), do: products()

def list_products(%User{} = user) do
  from p in products(), where: p.department_id == ^user.department_id
end

defp products do
  from p in Product, select: %{id: p.id, name: p.name, price: p.price}
end
```

Filters, search, exports and bulk actions all work on this query, so none of them reaches other rows.

## Examples

### Date Range

```elixir
defp filter_dates(query, %{"from" => from, "to" => to}) do
  with {:ok, from} <- Date.from_iso8601(from),
       {:ok, to} <- Date.from_iso8601(to) do
    # inserted_at has a time, so compare it with one
    from = NaiveDateTime.new!(from, ~T[00:00:00])
    to = NaiveDateTime.new!(Date.add(to, 1), ~T[00:00:00])

    from o in query, where: o.inserted_at >= ^from and o.inserted_at < ^to
  else
    _ -> query
  end
end

defp filter_dates(query, _data), do: query
```

With `timestamps(type: :utc_datetime)`, use `DateTime.new!/2`.

### Sort Modes

```elixir
def sort_query(query, %{"by" => "ranking"}) do
  query |> exclude(:order_by) |> order_by([ranking: r], asc: r.position)
end

def sort_query(query, %{"by" => "name"}) do
  query |> exclude(:order_by) |> order_by([c], asc: c.name)
end

def sort_query(query, _data), do: query
```

`exclude(:order_by)` drops the sort of the column headers. `[ranking: r]` needs `as: :ranking` in the data
provider's query.

### Extra Values

`select_merge` adds a key to each row. Give it a field in `fields/0` of a data provider table, without
`sortable`, to show it:

```elixir
defp with_sales(query, %{"period" => period}) when period != "" do
  from p in query,
    left_join: s in Sale, on: s.product_id == p.id and s.period == ^period,
    group_by: p.id,
    select_merge: %{sales: sum(s.amount)}
end

defp with_sales(query, _data), do: query
```

## Reading the State

```elixir
case @options["filters"][:min_sales] do
  nil -> nil
  transformer -> transformer.options.applied_data["min"]
end
```

## Troubleshooting

**It isn't applied:**
- Check that the URL key (`filters[name]`) is the transformer's name in `filters/0`, and that the name isn't
  `search`
- Print the query with `debug: :query` in [Table Options](table-options.md#debug-options)

**Its state is lost:**
- Name the inputs `filters[name][field]`, inside a form with `phx-change="sort"`
- Don't define `handle_params/3`; LiveTable does
