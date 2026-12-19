defmodule ShutUpWeb.RelativeTimeTest do
  use ExUnit.Case, async: true

  alias ShutUpWeb.RelativeTime

  doctest ShutUpWeb.RelativeTime

  @now ~U[2026-06-15 12:00:00Z]

  defp ago(seconds), do: DateTime.add(@now, -seconds, :second)

  describe "format/2 in English" do
    setup do
      Gettext.put_locale(ShutUpWeb.Gettext, "en")
      :ok
    end

    test "uses the right unit and plural form" do
      assert RelativeTime.format(ago(10), @now) == "just now"
      assert RelativeTime.format(ago(60), @now) == "1 minute ago"
      assert RelativeTime.format(ago(59 * 60), @now) == "59 minutes ago"
      assert RelativeTime.format(ago(3_600), @now) == "1 hour ago"
      assert RelativeTime.format(ago(5 * 3_600), @now) == "5 hours ago"
      assert RelativeTime.format(ago(86_400), @now) == "1 day ago"
      assert RelativeTime.format(ago(3 * 86_400), @now) == "3 days ago"
      assert RelativeTime.format(ago(30 * 86_400), @now) == "1 month ago"
      assert RelativeTime.format(ago(400 * 86_400), @now) == "1 year ago"
    end

    test "treats a time in the future as just now" do
      assert RelativeTime.format(DateTime.add(@now, 120, :second), @now) == "just now"
    end
  end

  describe "format/2 in French" do
    setup do
      Gettext.put_locale(ShutUpWeb.Gettext, "fr")
      :ok
    end

    test "is translated" do
      assert RelativeTime.format(ago(10), @now) == "à l'instant"
      assert RelativeTime.format(ago(60), @now) == "il y a 1 minute"
      assert RelativeTime.format(ago(5 * 60), @now) == "il y a 5 minutes"
      assert RelativeTime.format(ago(2 * 3_600), @now) == "il y a 2 heures"
      assert RelativeTime.format(ago(3 * 86_400), @now) == "il y a 3 jours"
      assert RelativeTime.format(ago(60 * 86_400), @now) == "il y a 2 mois"
      assert RelativeTime.format(ago(800 * 86_400), @now) == "il y a 2 ans"
    end
  end
end
