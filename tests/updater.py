"""Run from repository root with Python 3.11+. No MO2 installation required."""
from hashlib import sha256
import json
from pathlib import Path
import runpy
import sys
from unittest.mock import MagicMock, patch

modules = {name: MagicMock() for name in (
    "mobase", "PyQt6", "PyQt6.QtCore", "PyQt6.QtGui", "PyQt6.QtNetwork", "PyQt6.QtWidgets")}
modules["mobase"].IPluginTool = object
with patch.dict(sys.modules, modules):
    plugin = runpy.run_path("mo2/YaruncleUpdater.py")
data = b"test payload"
name = "YaruncleAddons-0.3.1.zip"
url = "https://github.com/Viktor100500/YaruncleAddons/releases/download/v0.3.1/" + name
asset = dict(name=name, browser_download_url=url, state="uploaded",
             size=len(data), digest="sha256:" + sha256(data).hexdigest())
patch_asset = {"name": "YaruncleAddons-Patch-0.3.0-to-0.3.1.zip"}
release = dict(tag_name="v0.3.1", assets=[patch_asset, asset], draft=False, prerelease=False)
assert plugin["version_tuple"]("0.10.0") > plugin["version_tuple"]("0.3.1")
for changes in ({"size": 0}, {"digest": None}, {"browser_download_url": url + ".exe"}):
    try:
        plugin["release"](dict(release, assets=[dict(asset, **changes)]))
    except ValueError:
        continue
    raise AssertionError(changes)

ui = plugin["QMessageBox"]
ui.question.return_value = ui.StandardButton.Yes
for payload in (data, data[:-1], data + b"x", b"x" * len(data)):
    tool = plugin["createPlugin"]()
    tool._parentWidget = lambda: None
    mo = MagicMock()
    mo.resolvePath.return_value = "/mods/Custom/gamedata/scripts/trio_pose.script"
    mo.modsPath.return_value = "/mods"
    mo.downloadsPath.return_value = str(Path.cwd())
    tool.init(mo)
    reply = tool.network.get.return_value
    reply.error.return_value = plugin["QNetworkReply"].NetworkError.NoError
    reply.isRunning.return_value = False
    reply.readAll.side_effect = [json.dumps(release).encode(), payload[:4], payload[4:]]
    with patch.object(Path, "open", create=True) as opened, patch.object(Path, "rename") as rename:
        with patch.object(Path, "is_file", return_value=True), patch.object(Path, "read_text", return_value="0.3.0"):
            tool.check(True)
            tool.checked()
            tool.consume()
            tool.finished()
        if payload == data:
            mo.installMod.assert_called_once_with(str(tool.dest), "Custom")
            rename.assert_called_once()
        else:
            mo.installMod.assert_not_called()
            rename.assert_not_called()
        assert not tool.busy
mo.resolvePath.return_value = str(Path("gamedata/scripts/trio_pose.script").resolve())
assert tool.installed()[0] == "0.3.1"
ui.question.reset_mock()
reply.readAll.side_effect = [json.dumps(release).encode()]
tool.check(True)
tool.checked()
ui.question.assert_not_called()
print("Updater OK")
