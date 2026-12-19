defmodule ShutUp.Media.Storage do
  @moduledoc """
  Behaviour implemented by file storage backends (local disk today, an object
  store such as S3 tomorrow).
  """

  @doc "Copies the file at `source_path` to `relative_path` in the store."
  @callback put(source_path :: Path.t(), relative_path :: String.t()) ::
              :ok | {:error, term()}

  @doc "Removes `relative_path` from the store. Missing files are not an error."
  @callback delete(relative_path :: String.t()) :: :ok
end
