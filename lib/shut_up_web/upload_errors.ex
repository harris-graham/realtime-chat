defmodule ShutUpWeb.UploadErrors do
  @moduledoc """
  Translates picture upload errors into messages for the user.

  Handles both the errors raised by LiveView (`:too_large`, `:not_accepted`,
  `:too_many_files`) and those returned by `ShutUp.Media.store_image/2`
  (`:too_large`, `:unsupported_type`, `:unreadable`).
  """

  use Gettext, backend: ShutUpWeb.Gettext

  @spec message(atom()) :: String.t()
  def message(:too_large), do: gettext("This picture is too large (5 MB maximum)")
  def message(:not_accepted), do: gettext("Only JPEG and PNG pictures are accepted")
  def message(:unsupported_type), do: message(:not_accepted)
  def message(:too_many_files), do: gettext("Only one picture can be sent at a time")
  def message(_other), do: gettext("This picture could not be uploaded")
end
