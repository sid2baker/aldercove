defmodule Workspace.Branding.PresetTest do
  use ExUnit.Case, async: true
  alias Workspace.{Branding.Preset, Icon}

  @moduletag :tmp_dir

  setup %{tmp_dir: root} do
    directory = Path.join(root, "team-one")
    File.mkdir!(directory)
    config = Path.join(directory, "preset.json")
    File.write!(config, ~s({"name": " Team One "}))
    %{directory: directory, config: config}
  end

  test "a name works alone or with editor metadata and a logo", %{
    tmp_dir: root,
    directory: directory,
    config: path
  } do
    assert Preset.load!("team-one", root) == %{name: "Team One", logo: nil}

    File.write!(path, ~s({"$schema":"../preset.schema.json","name":"Team One"}))
    {:ok, png} = Icon.encode(:binary.copy(<<0>>, Icon.byte_count()))
    File.write!(Path.join(directory, "logo.png"), png)
    assert %{name: "Team One", logo: ^png} = Preset.load!("team-one", root)
  end

  test "invalid settings identify the problem without printing input", %{
    tmp_dir: root,
    config: path
  } do
    for {json, message} <- [
          {~s({"name":"Private",}), ~r/byte offset/},
          {"[]", ~r/JSON object/},
          {"{}", ~r/Set name/},
          {~s({"name":42}), ~r/Set name/},
          {~s({"name":"Private","$schema":false}), ~r/\$schema/},
          {~S({"name":"Private\nTeam"}), ~r/Set name/},
          {~s({"name":"Private","typo":true}), ~r/Unknown field/},
          {~s({"name":"Private"}) <> String.duplicate(" ", 16_384), ~r/16 KiB/}
        ] do
      File.write!(path, json)
      error = assert_raise RuntimeError, message, fn -> Preset.load!("team-one", root) end
      refute error.message =~ "Private"
    end
  end

  test "invalid logos fail without disclosing file contents", %{tmp_dir: root, directory: dir} do
    File.write!(Path.join(dir, "logo.png"), "invalid content")

    error =
      assert_raise RuntimeError, ~r/logo.png/, fn -> Preset.load!("team-one", root) end

    refute error.message =~ "invalid content"
  end

  test "a damaged logo is rejected even with an intact header and trailer", %{
    tmp_dir: root,
    directory: dir
  } do
    {:ok, png} = Icon.encode(:binary.copy(<<0>>, Icon.byte_count()))
    <<header::binary-size(33), _length::32, "IDAT", _::binary>> = png
    <<prefix::binary-size(41), byte, tail::binary>> = png

    for damaged <- [
          <<prefix::binary, Bitwise.bxor(byte, 1), tail::binary>>,
          <<header::binary, 0::32, "IEND", 0xAE426082::32>>
        ] do
      File.write!(Path.join(dir, "logo.png"), damaged)
      assert_raise RuntimeError, ~r/Invalid APP_PRESET/, fn -> Preset.load!("team-one", root) end
    end
  end

  test "only local folders and regular files are accepted", %{
    tmp_dir: root,
    directory: dir,
    config: path
  } do
    File.ln_s!(dir, Path.join(root, "alias"))

    for preset <- ["missing", "team-one/../team-one", "alias"] do
      assert_raise RuntimeError, ~r/Invalid APP_PRESET/, fn -> Preset.load!(preset, root) end
    end

    File.rename!(path, Path.join(root, "private.json"))
    File.ln_s!("../private.json", path)
    assert_raise RuntimeError, ~r/Invalid APP_PRESET/, fn -> Preset.load!("team-one", root) end
  end
end
