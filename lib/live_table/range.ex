defmodule LiveTable.Range do
  @moduledoc """
  A module for handling numeric range-based filters in LiveTable.

  This module provides functionality for creating and managing range filters
  for numeric values. With Sutra UI it renders a range slider; without it, the
  configured `LiveTable.Components` module renders it.

  ## Options
  The module accepts the following options:
  - `:label` - The label text for the range filter
  - `:unit` - The unit to display after the label (optional)
  - `:min` - Minimum value of the range
  - `:max` - Maximum value of the range
  - `:step` - Step increment (integer for integers, float for decimals)
  - `:default_min`, `:default_max` - Where the slider starts (defaults to `:min` and `:max`). Rows
    aren't filtered until someone moves it
  - `:pips` - Show scale markers (boolean)
  - `:pips_mode` - `"positions"` (default), `"count"`, `"values"` or `"steps"`
  - `:pips_values` - Percentages for `"positions"`, values for `"values"`
  - `:slider_options` - `%{tooltips: true}` shows the value on the handles
  - `:css_classes` - CSS classes for the main container
  - `:slider_classes` - CSS classes for the slider element
  - `:label_classes` - CSS classes for the label element

  For default values, see: [LiveTable.Range source code](https://github.com/gurujada/live_table/blob/master/lib/live_table/range.ex)

  ## Examples

  ```elixir
  # Creating a numeric range filter with integer step
  Range.new(:price, "price_range", %{
    label: "Price Range",
    unit: "$",
    min: 0,
    max: 1000,
    step: 10
  })

  # Creating a range filter with float step
  Range.new(:rating, "rating_range", %{
    label: "Rating",
    min: 0.0,
    max: 5.0,
    step: 0.5
  })
  ```

  If you want to use the range filter with a joined schema, you can pass the field as a tuple:
  ```elixir
  Range.new({:products, :price}, "price", %{
    label: "Product Price",
    min: 0,
    max: 1000,
  })
  ```
  """

  import Ecto.Query
  import LiveTable.TableConfig, only: [deep_merge: 2]

  defstruct [:field, :key, :options]

  @default_options %{
    min: 0,
    max: 100,
    step: 1,
    default_min: 0,
    default_max: 100,
    current_min: nil,
    current_max: nil,
    label: "Range",
    pips: false,
    pips_mode: "positions",
    pips_values: [0, 25, 50, 75, 100],
    unit: "",
    css_classes: "",
    slider_classes: "w-full h-2 mt-6 mb-8",
    label_classes: "block text-sm font-medium leading-6 text-foreground",
    slider_options: %{
      tooltips: true
    }
  }

  @doc false
  def new(field, key, options) do
    complete_options =
      @default_options
      |> deep_merge(options)
      |> Map.put(
        :default_min,
        Map.get(options, :default_min, Map.get(options, :min, @default_options.min))
      )
      |> Map.put(
        :default_max,
        Map.get(options, :default_max, Map.get(options, :max, @default_options.max))
      )

    %__MODULE__{field: field, key: key, options: complete_options}
  end

  @doc false
  def apply(acc, %__MODULE__{field: {table, field}, options: options}) do
    {min_value, max_value} = get_min_max(options)

    dynamic(
      [{^table, t}],
      ^acc and fragment("? BETWEEN ? AND ?", field(t, ^field), ^min_value, ^max_value)
    )
  end

  @doc false
  def apply(acc, %__MODULE__{field: field, options: options}) when is_atom(field) do
    {min_value, max_value} = get_min_max(options)
    dynamic([p], ^acc and fragment("? BETWEEN ? AND ?", field(p, ^field), ^min_value, ^max_value))
  end

  @doc false
  def render(assigns) do
    {current_min, current_max} = get_current_min_max(assigns.applied_filters, assigns.key)

    assigns =
      assigns
      |> Map.put(:current_min, current_min)
      |> Map.put(:current_max, current_max)
      |> Map.put(:pips_config, build_pips_config(assigns.filter.options))

    LiveTable.Components.render(:range_filter, assigns)
  end

  defp build_pips_config(%{pips: false}), do: nil

  defp build_pips_config(%{pips: true, pips_mode: "positions", pips_values: values}) do
    %{mode: :positions, values: values}
  end

  defp build_pips_config(%{pips: true, pips_mode: "count", pips_values: values}) do
    %{mode: :count, count: length(values)}
  end

  defp build_pips_config(%{pips: true, pips_mode: "values", pips_values: values}) do
    %{mode: :values, values: values}
  end

  defp build_pips_config(%{pips: true, pips_mode: "steps"}) do
    %{mode: :steps}
  end

  defp build_pips_config(%{pips: true}) do
    # Default pips
    %{mode: :positions, values: [0, 25, 50, 75, 100]}
  end

  defp build_pips_config(_), do: nil

  defp get_current_min_max(applied_filters, key) do
    case Map.get(applied_filters, key) do
      nil -> {nil, nil}
      %{options: %{current_min: min, current_max: max}} -> {min, max}
    end
  end

  defp get_min_max(options) do
    min = Map.get(options, :current_min) || Map.get(options, :default_min)
    max = Map.get(options, :current_max) || Map.get(options, :default_max)
    {min, max}
  end
end
