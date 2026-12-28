"""Optional MO2 tool for the STALKER Anomaly instance."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import uuid

import mobase
from PyQt6.QtCore import QTimer, QUrl
from PyQt6.QtGui import QIcon
from PyQt6.QtNetwork import QNetworkAccessManager, QNetworkReply, QNetworkRequest
from PyQt6.QtWidgets import QMessageBox, QProgressDialog

REPO = "Viktor100500/YaruncleAddons"
LATEST = f"https://api.github.com/repos/{REPO}/releases/latest"
TITLE = "YaruncleAddons"


def version_tuple(text):
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", text):
        raise ValueError("Неизвестная версия " + text[:40])
    return tuple(map(int, text.split(".")))


def release(data):
    tag = data["tag_name"]
    if not tag.startswith("v") or data["draft"] or data["prerelease"]:
        raise ValueError("Ожидался стабильный выпуск")
    version_tuple(tag[1:])
    name = f"{TITLE}-{tag[1:]}.zip"
    url = f"https://github.com/{REPO}/releases/download/{tag}/{name}"
    asset, = [a for a in data["assets"] if a["name"] == name]
    if (asset["browser_download_url"] != url or asset["state"] != "uploaded"
            or not 0 < asset["size"] < 2**31
            or not re.fullmatch("sha256:[a-f0-9]{64}", asset.get("digest") or "")):
        raise ValueError("Не удалось проверить данные архива на GitHub")
    return tag[1:], url, asset["size"], asset["digest"][7:]


class Updater(mobase.IPluginTool):
    def name(self): return "YaruncleUpdater"
    def localizedName(self): return self.displayName()
    def author(self): return "Yaruncle"
    def version(self): return mobase.VersionInfo(1, 0, 0)
    def settings(self): return []
    def description(self): return "Проверяет обновления YaruncleAddons на GitHub при запуске MO2."
    def displayName(self): return "YaruncleAddons — проверить обновления"
    def tooltip(self): return self.description()
    def icon(self): return QIcon()

    def init(self, organizer):
        self.mo = organizer
        self.busy = False
        self.network = QNetworkAccessManager()
        organizer.onUserInterfaceInitialized(self.start)
        return True

    def start(self, window):
        QTimer.singleShot(2500, lambda: self.check(True) if window.isVisible() else None)

    def display(self):
        self.check(False)

    def installed(self):
        path = self.mo.resolvePath("gamedata/scripts/trio_pose.script")
        if not path:
            return None, TITLE
        root = Path(path).parents[2]
        marker = root / "gamedata/yaruncle-version.txt"
        current = marker.read_text(encoding="utf8").strip() if marker.is_file() else "0.0.0"
        version_tuple(current)
        return current, root.name if root.parent == Path(self.mo.modsPath()) else TITLE

    def get(self, url, callback):
        request = QNetworkRequest(QUrl(url))
        request.setRawHeader(b"User-Agent", b"YaruncleUpdater-MO2/1.0")
        request.setTransferTimeout(60000)
        self.reply = self.network.get(request)
        self.reply.finished.connect(callback)
        self.reply.finished.connect(self.reply.deleteLater)

    def check(self, automatic):
        if self.busy:
            return
        self.automatic = automatic
        try:
            self.initial = self.installed()
            if automatic and not self.initial[0]:
                return
            self.busy = True
            self.get(LATEST, self.checked)
        except Exception as exc:
            self.fail(exc)

    def fail(self, error):
        self.busy = False
        if not self.automatic:
            QMessageBox.warning(self._parentWidget(), TITLE, str(error))

    def checked(self):
        try:
            if self.reply.error() != QNetworkReply.NetworkError.NoError:
                raise IOError(self.reply.errorString())
            version, url, self.size, self.digest = release(json.loads(bytes(self.reply.readAll())))
            current, self.suggestion = self.initial
            if current and version_tuple(current) >= version_tuple(version):
                self.busy = False
                if not self.automatic:
                    QMessageBox.information(self._parentWidget(), TITLE, f"Установлена {current}. Обновлений нет.")
                return
            self.automatic = False
            message = (f"Скачать {TITLE} {version} ({self.size / 1e9:.2f} ГБ) и открыть установщик?\n"
                       "Только GAMMA 0.9.5.1. Закройте игру. При обновлении выберите «Заменить».\n"
                       f"https://github.com/{REPO}/releases/tag/v{version}")
            if QMessageBox.question(self._parentWidget(), TITLE, message) != QMessageBox.StandardButton.Yes:
                self.busy = False
                return
            folder = Path(self.mo.downloadsPath())
            if shutil.disk_usage(folder).free < self.size:
                raise IOError("Недостаточно места для загрузки")
            self.dest = folder / url.rsplit("/", 1)[1]
            if self.dest.exists():
                self.dest = folder / f"{self.dest.stem}-{uuid.uuid4().hex[:10]}.zip"
            self.part = folder / f"{self.dest.name}.{uuid.uuid4().hex}.part"
            self.hash = hashlib.sha256()
            self.count = 0
            self.problem = None
            self.progress = QProgressDialog(message.splitlines()[0], "Отмена", 0, 1001, self._parentWidget())
            self.progress.setLabelText(f"Загрузка {TITLE} {version}")
            self.stream = self.part.open("xb")
            try:
                self.get(url, self.finished)
                self.reply.setReadBufferSize(4 * 1024 * 1024)
                self.reply.readyRead.connect(self.consume)
                self.progress.canceled.connect(self.reply.abort)
                self.progress.show()
            except Exception:
                self.stream.close()
                self.progress.close()
                raise
        except Exception as exc:
            self.fail(exc)

    def consume(self):
        try:
            block = bytes(self.reply.readAll())
            self.count += len(block)
            if self.count > self.size:
                raise IOError("Архив больше ожидаемого")
            self.stream.write(block)
            self.hash.update(block)
            self.progress.setValue(self.count * 1000 // self.size)
        except Exception as exc:
            self.problem = exc
            if self.reply.isRunning():
                self.reply.abort()

    def finished(self):
        try:
            with self.stream:
                if self.problem:
                    raise self.problem
                if self.reply.error() != QNetworkReply.NetworkError.NoError:
                    raise IOError(self.reply.errorString())
                self.consume()
                if self.problem:
                    raise self.problem
                if self.count != self.size or self.hash.hexdigest() != self.digest:
                    raise IOError("Размер или SHA-256 архива не совпадает с GitHub")
            if self.dest.exists():
                raise FileExistsError(self.dest)
            self.part.rename(self.dest)
            if self.installed() != self.initial:
                raise RuntimeError(f"Профиль изменился. Архив сохранён в {self.dest}")
            self.progress.hide()
            self.mo.installMod(str(self.dest), self.suggestion)
            self.busy = False
        except Exception as exc:
            self.fail(f"{exc}\nЗагрузка в {self.part.parent}")
        finally:
            self.progress.hide()
            self.progress.deleteLater()


def createPlugin():
    return Updater()
