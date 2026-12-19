defmodule ShutUpWeb.RelativeTime do
  @moduledoc """
  Human friendly elapsed time ("il y a 5 minutes"), translated with Gettext.
  """

  use Gettext, backend: ShutUpWeb.Gettext

  @minute 60
  @hour 60 * @minute
  @day 24 * @hour
  @month 30 * @day
  @year 365 * @day

  @doc """
  Formats the time elapsed between `datetime` and `now`.

  ## Examples

      iex> now = ~U[2026-01-01 12:00:00Z]
      iex> Gettext.put_locale(ShutUpWeb.Gettext, "en")
      iex> ShutUpWeb.RelativeTime.format(~U[2026-01-01 11:55:00Z], now)
      "5 minutes ago"
  """
  @spec format(DateTime.t(), DateTime.t()) :: String.t()
  def format(%DateTime{} = datetime, now \\ DateTime.utc_now()) do
    seconds = max(DateTime.diff(now, datetime, :second), 0)

    cond do
      seconds < @minute ->
        gettext("just now")

      seconds < @hour ->
        ngettext("%{count} minute ago", "%{count} minutes ago", div(seconds, @minute))

      seconds < @day ->
        ngettext("%{count} hour ago", "%{count} hours ago", div(seconds, @hour))

      seconds < @month ->
        ngettext("%{count} day ago", "%{count} days ago", div(seconds, @day))

      seconds < @year ->
        ngettext("%{count} month ago", "%{count} months ago", div(seconds, @month))

      true ->
        ngettext("%{count} year ago", "%{count} years ago", div(seconds, @year))
    end
  end
end
