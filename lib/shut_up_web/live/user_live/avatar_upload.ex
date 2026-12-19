defmodule ShutUpWeb.UserLive.AvatarUpload do
  @moduledoc """
  Shared avatar upload handling for the registration and settings screens.
  """

  import Phoenix.LiveView

  alias ShutUp.Media

  @doc "Configures the `:avatar` upload on the socket."
  @spec allow(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  def allow(socket) do
    allow_upload(socket, :avatar,
      accept: ~w(.jpg .jpeg .png),
      max_entries: 1,
      max_file_size: Media.max_bytes(),
      auto_upload: true
    )
  end

  @doc """
  Stores the uploaded avatar, if any. Returns `{:ok, nil}` when nothing was
  uploaded.
  """
  @spec consume(Phoenix.LiveView.Socket.t()) :: {:ok, String.t() | nil} | {:error, atom()}
  def consume(socket) do
    results =
      consume_uploaded_entries(socket, :avatar, fn %{path: path}, _entry ->
        {:ok, Media.store_image(path, :avatar)}
      end)

    case results do
      [] -> {:ok, nil}
      [{:ok, avatar_path}] -> {:ok, avatar_path}
      [{:error, reason}] -> {:error, reason}
    end
  end

  @doc "Merges a stored avatar path into form params."
  @spec put_avatar(map(), String.t() | nil) :: map()
  def put_avatar(params, nil), do: params
  def put_avatar(params, avatar_path), do: Map.put(params, "avatar_path", avatar_path)
end
