defmodule ShutUpWeb.UploadErrorsTest do
  use ExUnit.Case, async: true

  alias ShutUpWeb.UploadErrors

  test "explains each known upload error" do
    for reason <- [:too_large, :not_accepted, :unsupported_type, :too_many_files] do
      assert UploadErrors.message(reason) =~ "picture"
    end
  end

  test "treats a file the same way whether LiveView or Media rejected its type" do
    assert UploadErrors.message(:unsupported_type) == UploadErrors.message(:not_accepted)
  end

  test "falls back to a generic message" do
    assert UploadErrors.message(:unreadable) == "This picture could not be uploaded"
  end
end
