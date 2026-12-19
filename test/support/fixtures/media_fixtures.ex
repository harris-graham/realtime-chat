defmodule ShutUp.MediaFixtures do
  @moduledoc """
  Test helpers that create small files on disk to exercise `ShutUp.Media`.
  """

  use Boundary, top_level?: true, check: [in: false, out: false]

  @png_signature <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A>>
  @jpeg_signature <<0xFF, 0xD8, 0xFF, 0xE0>>

  @doc "Writes a file starting with a valid PNG signature and returns its path."
  def png_file_fixture, do: write_file(@png_signature <> "fake-png-body", ".png")

  @doc "Writes a file starting with a valid JPEG signature and returns its path."
  def jpeg_file_fixture, do: write_file(@jpeg_signature <> "fake-jpeg-body", ".jpg")

  @doc "Writes a text file named like a picture and returns its path."
  def fake_image_file_fixture, do: write_file("<html>not an image</html>", ".png")

  @doc "Writes a valid PNG that is bigger than the allowed size."
  def oversized_png_file_fixture do
    write_file(@png_signature <> :binary.copy(<<0>>, ShutUp.Media.max_bytes() + 1), ".png")
  end

  defp write_file(content, extension) do
    path =
      Path.join(
        System.tmp_dir!(),
        "shut_up_fixture_#{System.unique_integer([:positive])}#{extension}"
      )

    File.write!(path, content)
    ExUnit.Callbacks.on_exit(fn -> File.rm(path) end)
    path
  end
end
