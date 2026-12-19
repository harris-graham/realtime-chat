defmodule ShutUpWeb.Plugs.UploadsTest do
  use ShutUpWeb.ConnCase, async: true

  import ShutUp.MediaFixtures

  alias ShutUp.Media

  test "serves a stored picture with nosniff", %{conn: conn} do
    {:ok, path} = Media.store_image(png_file_fixture(), :avatar)

    conn = get(conn, Media.url(path))

    assert response(conn, 200)
    assert get_resp_header(conn, "content-type") == ["image/png"]
    assert get_resp_header(conn, "x-content-type-options") == ["nosniff"]
    Media.delete(path)
  end

  test "does not serve anything outside the picture folders", %{conn: conn} do
    File.mkdir_p!(Media.root_dir())
    File.write!(Path.join(Media.root_dir(), "secret.txt"), "private")

    conn = get(conn, "/uploads/secret.txt")

    assert response(conn, 404) != "private"
  end

  test "rejects path traversal", %{conn: conn} do
    assert_error_sent 400, fn -> get(conn, "/uploads/avatars/../../mix.exs") end
  end

  test "answers 404 for a picture that does not exist", %{conn: conn} do
    assert response(get(conn, "/uploads/avatars/missing.png"), 404)
  end
end
