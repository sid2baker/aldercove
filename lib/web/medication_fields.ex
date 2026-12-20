defmodule Aldercove.Web.MedicationFields do
  use Phoenix.Component
  use Gettext, backend: Aldercove.Web.Gettext
  alias Aldercove.Medication.Draft

  attr(:field, :string, required: true)
  attr(:name, :string, required: true)
  attr(:value, :string, required: true)
  attr(:original, :string, default: nil)

  def editor(assigns) do
    ~H"""
    <%= cond do %>
      <% @field == "as_needed" -> %>
        <select name={@name}>
          <option :for={v <- ["", "yes", "no"]} value={v} selected={v == (@value || "")}>
            {if v == "", do: gettext("Unknown"), else: display(@field, v)}
          </option>
        </select>
      <% @field == "notes" or String.contains?(@original || @value || "", "\n") -> %>
        <textarea name={@name} rows="2" maxlength="2000" autocomplete="off">{@value}</textarea>
      <% true -> %>
        <input name={@name} value={@value} maxlength="2000" autocomplete="off" />
    <% end %>
    """
  end

  def labels(cell) do
    case Draft.attributes(cell) do
      [] -> label(nil)
      keys -> Enum.map_join(keys, " · ", &label/1)
    end
  end

  def options,
    do: [
      {nil, gettext("Unassigned")},
      {"ignore", gettext("Ignore")} | Enum.map(Draft.keys(), &{&1, label(&1)})
    ]

  def label("product"), do: gettext("Trade name")
  def label("description"), do: gettext("Combined description")
  def label("strength"), do: gettext("Strength")
  def label("form"), do: gettext("Dosage form")
  def label("package"), do: gettext("Package / PZN")
  def label("dose"), do: gettext("Dosage")
  def label("notes"), do: gettext("Instructions")
  def label("active_ingredient"), do: gettext("Active ingredient")
  def label("active_ingredient_" <> n), do: gettext("Active ingredient %{number}", number: n)
  def label("strength_" <> n), do: gettext("Strength %{number}", number: n)
  def label("dosage_unit"), do: gettext("Dosage unit")
  def label("indication"), do: gettext("Reason for treatment")
  def label("pzn"), do: "PZN"
  def label("package_size"), do: gettext("Package size")
  def label("route"), do: gettext("Route of administration")
  def label("start_date"), do: gettext("Start date")
  def label("end_date"), do: gettext("End date")
  def label("as_needed"), do: gettext("As needed")
  def label("maximum_daily_dose"), do: gettext("Maximum daily dose")
  def label("weekday"), do: gettext("Day of week")
  def label("morning"), do: gettext("Morning")
  def label("noon"), do: gettext("Noon")
  def label("evening"), do: gettext("Evening")
  def label("night"), do: gettext("Night")
  def label("ignore"), do: gettext("Ignore")
  def label(nil), do: gettext("Column")

  def display("as_needed", "yes"), do: gettext("Yes")
  def display("as_needed", "no"), do: gettext("No")
  def display(_, value), do: value
end
