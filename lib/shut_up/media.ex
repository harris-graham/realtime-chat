defmodule ShutUp.Media do
  @moduledoc """
  Validated image storage for avatars and message pictures.

  Every file is checked for size and for a real JPEG/PNG signature (the client
  supplied name or content type is never trusted), then handed to the
  configured `ShutUp.Media.Storage` adapter.

  Files are addressed by a relative path such as `"avatars/<uuid>.png"`, which
  is what gets saved in the database.
  """

  use Boundary, deps: [], exports: [Storage]

  @max_bytes 5_000_000
  @jpeg_signature <<0xFF, 0xD8, 0xFF>>
  @png_signature <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A>>

  @type kind :: :avatar | :message_image
  @type error :: :too_large | :unsupported_type | :unreadable

  @doc "Maximum accepted file size, in bytes."
  @spec max_bytes() :: pos_integer()
  def max_bytes, do: @max_bytes

  @doc """
  Validates the file at `source_path` and stores it. Returns its relative path.
  """
  @spec store_image(Path.t(), kind()) :: {:ok, String.t()} | {:error, error()}
  def store_image(source_path, kind) when kind in [:avatar, :message_image] do
    with {:ok, size} <- file_size(source_path),
         :ok <- check_size(size),
         {:ok, extension} <- detect_extension(source_path) do
      relative_path = Path.join(directory(kind), "#{Ecto.UUID.generate()}#{extension}")

      case storage().put(source_path, relative_path) do
        :ok -> {:ok, relative_path}
        {:error, _reason} -> {:error, :unreadable}
      end
    end
  end

  @doc "Deletes a stored file. Unknown or unsafe paths are ignored."
  @spec delete(String.t() | nil) :: :ok
  def delete(nil), do: :ok

  def delete(relative_path) when is_binary(relative_path) do
    case Path.safe_relative(relative_path) do
      {:ok, safe_path} -> storage().delete(safe_path)
      :error -> :ok
    end
  end

  @doc "Public URL path for a stored file, or `nil` when there is none."
  @spec url(String.t() | nil) :: String.t() | nil
  def url(nil), do: nil
  def url(relative_path), do: "/uploads/" <> relative_path

  @doc "Directory on disk that holds the uploaded files."
  @spec root_dir() :: Path.t()
  def root_dir, do: Keyword.fetch!(config(), :root)

  defp directory(:avatar), do: "avatars"
  defp directory(:message_image), do: "messages"

  defp file_size(path) do
    case File.stat(path) do
      {:ok, %File.Stat{size: size}} -> {:ok, size}
      {:error, _reason} -> {:error, :unreadable}
    end
  end

  defp check_size(size) when size > @max_bytes, do: {:error, :too_large}
  defp check_size(_size), do: :ok

  # `path` is the temporary file created for the upload, never a user-supplied path.
  defp detect_extension(path) do
    case File.open(path, [:read, :binary], &IO.binread(&1, 8)) do
      {:ok, @png_signature} -> {:ok, ".png"}
      {:ok, <<@jpeg_signature, _rest::binary>>} -> {:ok, ".jpg"}
      {:ok, _other} -> {:error, :unsupported_type}
      {:error, _reason} -> {:error, :unreadable}
    end
  end

  defp storage, do: Keyword.get(config(), :storage, ShutUp.Media.Storage.Local)
  defp config, do: Application.fetch_env!(:shut_up, __MODULE__)
end
