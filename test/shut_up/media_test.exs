defmodule ShutUp.MediaTest do
  use ExUnit.Case, async: true

  import ShutUp.MediaFixtures

  alias ShutUp.Media

  describe "store_image/2" do
    test "stores a PNG in the avatars directory" do
      assert {:ok, "avatars/" <> name = path} = Media.store_image(png_file_fixture(), :avatar)
      assert Path.extname(name) == ".png"
      assert File.exists?(Path.join(Media.root_dir(), path))
      Media.delete(path)
    end

    test "stores a JPEG in the messages directory" do
      assert {:ok, "messages/" <> name = path} =
               Media.store_image(jpeg_file_fixture(), :message_image)

      assert Path.extname(name) == ".jpg"
      Media.delete(path)
    end

    test "chooses the extension from the content, not from the file name" do
      assert {:error, :unsupported_type} = Media.store_image(fake_image_file_fixture(), :avatar)
    end

    test "rejects files above the size limit" do
      assert {:error, :too_large} = Media.store_image(oversized_png_file_fixture(), :avatar)
    end

    test "reports a missing file" do
      assert {:error, :unreadable} = Media.store_image("/does/not/exist.png", :avatar)
    end
  end

  describe "delete/1" do
    test "removes a stored file" do
      {:ok, path} = Media.store_image(png_file_fixture(), :avatar)

      assert :ok = Media.delete(path)
      refute File.exists?(Path.join(Media.root_dir(), path))
    end

    test "accepts nil and unknown files" do
      assert :ok = Media.delete(nil)
      assert :ok = Media.delete("avatars/missing.png")
    end

    test "never reaches outside the media directory" do
      outside =
        Path.join(
          Path.dirname(Media.root_dir()),
          "outside_#{System.unique_integer([:positive])}.txt"
        )

      File.write!(outside, "keep me")

      assert :ok = Media.delete("../" <> Path.basename(outside))
      assert File.exists?(outside)
      File.rm!(outside)
    end
  end

  describe "url/1" do
    test "builds the public path" do
      assert Media.url("avatars/a.png") == "/uploads/avatars/a.png"
      assert is_nil(Media.url(nil))
    end
  end
end
