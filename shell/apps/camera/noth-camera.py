#!/usr/bin/env python3
"""Noth OS — Appareil photo

Maquette « 09 · Appareil photo » : viseur avec grille et carré de mise au point rouge, modes PHOTO /
VIDÉO / PORTRAIT, flash (l'écran s'illumine) et minuteur, choix de la caméra (caméra du PC ou
téléphone via KDE Connect), galerie. Interface en QML (Main.qml), logique ici.

- Photo : l'image affichée dans le viseur au moment du déclic, enregistrée en JPEG dans
  ~/Images/Appareil photo (sens réel : le viseur est en miroir, la photo ne l'est pas).
- Portrait : cadrage 4:5 et arrière-plan flouté autour du sujet.
- Vidéo : format choisi selon ce que la machine sait encoder (MP4/H.264, sinon WebM/VP9 ou VP8…),
  avec le son du micro, dans ~/Vidéos/Appareil photo.
- Téléphone : KDE Connect ouvre l'appareil photo du téléphone et renvoie la photo prise.

Usage : noth-camera            (NOTH_CAMERA_TEST=1 : caméra de test, images de synthèse)
"""
import math
import os
import shutil
import subprocess
import sys
import threading
import time

from PySide6.QtCore import (Property, QObject, QPointF, QRectF, QStandardPaths, Qt, QTimer, QUrl, Signal,
                            Slot)
from PySide6.QtGui import (QColor, QFont, QFontDatabase, QGuiApplication, QIcon, QImage, QLinearGradient,
                           QPainter, QRadialGradient, QTransform)
from PySide6.QtMultimedia import (QAudioInput, QCamera, QCameraDevice, QMediaCaptureSession, QMediaDevices,
                                  QMediaFormat, QMediaRecorder, QVideoFrame, QVideoFrameFormat, QVideoSink)
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow  # noqa: F401 — la fenêtre QML est vue comme une QQuickWindow

HERE = os.path.dirname(os.path.abspath(__file__))
HOME = os.path.expanduser("~")
IMAGE_EXT = {".jpg", ".jpeg", ".png", ".webp", ".heic"}
VIDEO_EXT = {".mp4", ".webm", ".mkv", ".mov"}


def folder(kind):
    base = QStandardPaths.writableLocation(QStandardPaths.PicturesLocation if kind == "photo"
                                           else QStandardPaths.MoviesLocation)
    if not base:
        base = os.path.join(HOME, "Images" if kind == "photo" else "Vidéos")
    return os.path.join(base, "Appareil photo")


def stamp():
    return time.strftime("%Y-%m-%d %H-%M-%S")


def unique(path):
    root, ext = os.path.splitext(path)
    n = 2
    while os.path.exists(path):
        path = f"{root} ({n}){ext}"
        n += 1
    return path


def detach(cmd):
    try:
        subprocess.Popen(cmd, start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL)
        return True
    except OSError:
        return False


# --- Format des vidéos : le premier que cette machine sait encoder -------------------------------
VIDEO_PREFS = [
    (QMediaFormat.MPEG4, QMediaFormat.VideoCodec.H264, ".mp4"),
    (QMediaFormat.WebM, QMediaFormat.VideoCodec.VP9, ".webm"),
    (QMediaFormat.WebM, QMediaFormat.VideoCodec.VP8, ".webm"),
    (QMediaFormat.Matroska, QMediaFormat.VideoCodec.H264, ".mkv"),
    (QMediaFormat.Matroska, QMediaFormat.VideoCodec.VP9, ".mkv"),
    (QMediaFormat.Matroska, QMediaFormat.VideoCodec.AV1, ".mkv"),
    (QMediaFormat.MPEG4, QMediaFormat.VideoCodec.H265, ".mp4"),
    (QMediaFormat.MPEG4, QMediaFormat.VideoCodec.MPEG4, ".mp4"),
    (QMediaFormat.Matroska, QMediaFormat.VideoCodec.MotionJPEG, ".mkv"),
]
AUDIO_PREFS = [QMediaFormat.AudioCodec.AAC, QMediaFormat.AudioCodec.Opus, QMediaFormat.AudioCodec.Vorbis,
               QMediaFormat.AudioCodec.MP3, QMediaFormat.AudioCodec.FLAC]


def pick_video_format():
    for container, codec, ext in VIDEO_PREFS:
        fmt = QMediaFormat(container)
        if codec in fmt.supportedVideoCodecs(QMediaFormat.Encode):
            fmt.setVideoCodec(codec)
            audio = fmt.supportedAudioCodecs(QMediaFormat.Encode)
            for a in AUDIO_PREFS:
                if a in audio:
                    fmt.setAudioCodec(a)
                    break
            return fmt, ext
    return None, ""


def best_format(device):
    """Format de la caméra : la meilleure définition jusqu'à 1080p, à 24 images/s au moins si possible."""
    best, best_key = None, None
    for f in device.videoFormats():
        r = f.resolution()
        fps = f.maxFrameRate()
        key = (r.height() <= 1080, min(fps, 30) >= 24, r.width() * r.height() if r.height() <= 1080 else 0,
               min(fps, 30), f.pixelFormat() != QVideoFrameFormat.PixelFormat.Format_Jpeg)
        if best_key is None or key > best_key:
            best, best_key = f, key
    return best


# --- Portrait : cadrage 4:5 et arrière-plan flouté --------------------------------------------------
def portrait(img):
    img = img.convertToFormat(QImage.Format_RGB32)
    w, h = img.width(), img.height()
    tw = min(w, round(h * 4 / 5))
    th = min(h, round(tw * 5 / 4))
    sharp = img.copy((w - tw) // 2, (h - th) // 2, tw, th)
    # Flou : réduction puis agrandissement lissés (deux passes, bord doux)
    small = sharp.scaled(max(8, tw // 18), max(10, th // 18), Qt.IgnoreAspectRatio, Qt.SmoothTransformation)
    small = small.scaled(max(16, tw // 9), max(20, th // 9), Qt.IgnoreAspectRatio, Qt.SmoothTransformation)
    blurred = small.scaled(tw, th, Qt.IgnoreAspectRatio, Qt.SmoothTransformation)
    # Masque du sujet : ovale net au centre, fondu vers le bord
    mask = QImage(tw, th, QImage.Format_ARGB32_Premultiplied)
    mask.fill(Qt.transparent)
    p = QPainter(mask)
    p.setRenderHint(QPainter.Antialiasing)
    p.translate(tw / 2, th * 0.46)
    p.scale(tw * 0.40, th * 0.46)
    g = QRadialGradient(QPointF(0, 0), 1.0)
    g.setColorAt(0.0, QColor(0, 0, 0, 255))
    g.setColorAt(0.62, QColor(0, 0, 0, 255))
    g.setColorAt(1.0, QColor(0, 0, 0, 0))
    p.setPen(Qt.NoPen)
    p.setBrush(g)
    p.drawEllipse(QPointF(0, 0), 1.0, 1.0)
    p.end()
    subject = sharp.convertToFormat(QImage.Format_ARGB32_Premultiplied)
    p = QPainter(subject)
    p.setCompositionMode(QPainter.CompositionMode_DestinationIn)
    p.drawImage(0, 0, mask)
    p.end()
    out = blurred.convertToFormat(QImage.Format_RGB32)
    p = QPainter(out)
    p.drawImage(0, 0, subject)
    # Léger vignettage
    v = QRadialGradient(QPointF(tw / 2, th / 2), max(tw, th) * 0.75)
    v.setColorAt(0.6, QColor(0, 0, 0, 0))
    v.setColorAt(1.0, QColor(0, 0, 0, 70))
    p.fillRect(QRectF(0, 0, tw, th), v)
    p.end()
    return out


# --- Téléphones (KDE Connect) ------------------------------------------------------------------
def phones():
    """[(id, nom)] des téléphones appairés et joignables."""
    if not shutil.which("kdeconnect-cli"):
        return []
    try:
        r = subprocess.run(["kdeconnect-cli", "-a", "--id-name-only"], capture_output=True, text=True, timeout=6)
    except (OSError, subprocess.SubprocessError):
        return []
    out = []
    for line in r.stdout.splitlines():
        dev_id, _sp, name = line.strip().partition(" ")
        if dev_id:
            out.append((dev_id, name.strip() or "Téléphone"))
    return out


# --- Caméra de test (NOTH_CAMERA_TEST=1) : images de synthèse ----------------------------------
def test_frame(n, w=1280, h=720):
    img = QImage(w, h, QImage.Format_RGB32)
    p = QPainter(img)
    g = QLinearGradient(0, 0, w, h)
    g.setColorAt(0, QColor("#2B2F36"))
    g.setColorAt(1, QColor("#121316"))
    p.fillRect(0, 0, w, h, g)
    p.setRenderHint(QPainter.Antialiasing)
    # « Visage » qui bouge doucement, mire de couleurs à gauche
    cx = w / 2 + math.sin(n / 20) * w * 0.05
    p.setBrush(QColor("#C99C7A"))
    p.setPen(Qt.NoPen)
    p.drawEllipse(QPointF(cx, h * 0.45), h * 0.17, h * 0.22)
    p.setBrush(QColor("#3A4A66"))
    p.drawEllipse(QPointF(cx, h * 1.02), h * 0.36, h * 0.32)
    for i, c in enumerate(["#E3242B", "#F2F2F2", "#3D7BFF", "#FFB000"]):
        p.fillRect(QRectF(40, 40 + i * 50, 120, 36), QColor(c))
    p.setPen(QColor("#F2F2F2"))
    f = QFont("Space Grotesk")
    f.setPixelSize(28)
    p.setFont(f)
    p.drawText(QRectF(0, h - 70, w - 40, 40), Qt.AlignRight, f"CAMÉRA DE TEST · {n}")
    p.end()
    return img


class Camera(QObject):
    stateChanged = Signal()
    galleryChanged = Signal()
    flashRequested = Signal()
    flashDone = Signal()
    toast = Signal(str)
    captured = Signal(str)          # chemin du fichier enregistré
    _saved = Signal(str, str)       # chemin, message d'erreur (depuis un fil)
    _phonesFound = Signal(list)

    def __init__(self, test=False):
        super().__init__()
        self.test = test
        self._mode = "photo"
        self._flash = False
        self._timer = 0
        self._countdown = 0
        self._sources = []
        self._source = -1
        self._phones = []
        self._info = ""
        self._error = ""
        self._live = False
        self._recording = False
        self._duration = 0
        self._busy = False
        self._mirror = True
        self._frame = None
        self._frame_size = (0, 0)
        self._gallery = (0, "", False)
        self.qml_sink = None
        self.camera = None
        self.frame_input = None

        self.session = QMediaCaptureSession(self)
        self.sink = QVideoSink(self)
        self.sink.videoFrameChanged.connect(self._on_frame)
        self.session.setVideoSink(self.sink)
        self.recorder = QMediaRecorder(self)
        self.session.setRecorder(self.recorder)
        self.recorder.recorderStateChanged.connect(self._on_recorder_state)
        self.recorder.durationChanged.connect(self._on_duration)
        self.recorder.errorOccurred.connect(self._on_recorder_error)
        self.audio = None
        if not QMediaDevices.defaultAudioInput().isNull():
            self.audio = QAudioInput(self)
            self.session.setAudioInput(self.audio)
        self.devices = QMediaDevices(self)
        self.devices.videoInputsChanged.connect(self.refresh_sources)

        self.countdown_timer = QTimer(self)
        self.countdown_timer.setInterval(1000)
        self.countdown_timer.timeout.connect(self._tick)
        self.flash_timer = QTimer(self)
        self.flash_timer.setSingleShot(True)
        self.flash_timer.setInterval(260)
        self.flash_timer.timeout.connect(self._capture_now)
        self.phone_timer = QTimer(self)
        self.phone_timer.setInterval(20000)
        self.phone_timer.timeout.connect(self._look_for_phones)
        self.phone_timer.start()
        self._saved.connect(self._after_save, Qt.QueuedConnection)
        self._phonesFound.connect(self._set_phones, Qt.QueuedConnection)
        self.test_timer = None
        self.test_n = 0

        self.refresh_gallery()
        self.refresh_sources()
        self._look_for_phones()

    # --- Propriétés lues par l'interface ---------------------------------------------------------
    @Property(str, notify=stateChanged)
    def mode(self):
        return self._mode

    @Property(bool, notify=stateChanged)
    def flash(self):
        return self._flash

    @Property(int, notify=stateChanged)
    def timer(self):
        return self._timer

    @Property(int, notify=stateChanged)
    def countdown(self):
        return self._countdown

    @Property("QVariantList", notify=stateChanged)
    def sources(self):
        return self._sources

    @Property(int, notify=stateChanged)
    def source(self):
        return self._source

    @Property(str, notify=stateChanged)
    def sourceKind(self):
        return self._sources[self._source]["kind"] if 0 <= self._source < len(self._sources) else ""

    @Property(str, notify=stateChanged)
    def info(self):
        return self._info

    @Property(str, notify=stateChanged)
    def error(self):
        return self._error

    @Property(bool, notify=stateChanged)
    def live(self):
        return self._live

    @Property(bool, notify=stateChanged)
    def recording(self):
        return self._recording

    @Property(str, notify=stateChanged)
    def duration(self):
        s = self._duration // 1000
        return f"{s // 60:02d}:{s % 60:02d}"

    @Property(bool, notify=stateChanged)
    def busy(self):
        return self._busy

    @Property(bool, notify=stateChanged)
    def mirror(self):
        return self._mirror

    @Property(bool, notify=stateChanged)
    def canRecord(self):
        return pick_video_format()[0] is not None

    @Property(int, notify=galleryChanged)
    def galleryCount(self):
        return self._gallery[0]

    @Property(str, notify=galleryChanged)
    def lastShot(self):
        return QUrl.fromLocalFile(self._gallery[1]).toString() if self._gallery[1] else ""

    @Property(bool, notify=galleryChanged)
    def lastIsVideo(self):
        return self._gallery[2]

    # --- Sources ---------------------------------------------------------------------------------
    @Slot()
    def refresh_sources(self):
        current = self._sources[self._source]["key"] if 0 <= self._source < len(self._sources) else None
        out = []
        cams = QMediaDevices.videoInputs()
        for i, dev in enumerate(cams):
            name = "Caméra du PC" if len(cams) == 1 else (dev.description() or f"Caméra {i + 1}")
            out.append({"kind": "pc", "name": name, "key": "cam:" + bytes(dev.id()).decode(errors="replace"),
                        "index": i})
        if self.test:
            out.insert(0, {"kind": "pc", "name": "Caméra de test", "key": "test", "index": -1})
        for dev_id, name in self._phones:
            out.append({"kind": "phone", "name": name, "key": "phone:" + dev_id, "id": dev_id})
        self._sources = out
        keys = [s["key"] for s in out]
        if current in keys:
            self._source = keys.index(current)
            self.stateChanged.emit()
        else:
            self.setSource(0 if out else -1)

    def _look_for_phones(self):
        threading.Thread(target=lambda: self._phonesFound.emit(phones()), daemon=True).start()

    @Slot(list)
    def _set_phones(self, found):
        found = [tuple(x) for x in found]
        if found != self._phones:
            self._phones = found
            self.refresh_sources()

    @Slot(int)
    def setSource(self, index):
        if self._recording:
            return
        self._stop_camera()
        self._source = index
        self._error = ""
        self._info = ""
        if not (0 <= index < len(self._sources)):
            self._error = "Aucune caméra trouvée"
            self.stateChanged.emit()
            return
        src = self._sources[index]
        if src["kind"] == "phone":
            if self._mode != "photo":
                self._mode = "photo"
            self._info = "PHOTO À DISTANCE · " + src["name"].upper()
        elif src["key"] == "test":
            self._start_test_camera()
        else:
            self._start_camera(QMediaDevices.videoInputs()[src["index"]])
        self.stateChanged.emit()

    def _stop_camera(self):
        if self.camera is not None:
            self.camera.stop()
            self.session.setCamera(None)
            self.camera.deleteLater()
            self.camera = None
        if self.test_timer is not None:
            self.test_timer.stop()
        self._live = False
        self._frame = None

    def _start_camera(self, dev):
        self.camera = QCamera(dev, self)
        fmt = best_format(dev)
        if fmt is not None and not fmt.isNull():
            self.camera.setCameraFormat(fmt)
            r = fmt.resolution()
            fps = round(min(fmt.maxFrameRate(), 60))
            self._info = f"{r.height()}P · {fps} IPS · {self._sources[self._source]['name'].upper()}"
        else:
            self._info = self._sources[self._source]["name"].upper()
        self.camera.errorOccurred.connect(self._on_camera_error)
        self.camera.activeChanged.connect(self._on_active)
        self.session.setCamera(self.camera)
        self.camera.start()
        self._mirror = True

    def _start_test_camera(self):
        from PySide6.QtMultimedia import QVideoFrameInput
        if self.frame_input is None:
            self.frame_input = QVideoFrameInput(QVideoFrameFormat(), self)
            self.session.setVideoFrameInput(self.frame_input)
        if self.test_timer is None:
            self.test_timer = QTimer(self)
            self.test_timer.setInterval(33)
            self.test_timer.timeout.connect(self._push_test_frame)
        self.test_timer.start()
        self._info = "720P · 30 IPS · CAMÉRA DE TEST"
        self._mirror = True

    def _push_test_frame(self):
        self.test_n += 1
        frame = QVideoFrame(test_frame(self.test_n))
        frame.setStreamFrameRate(30)
        self.frame_input.sendVideoFrame(frame)

    def _on_active(self, active):
        if not active and self._live:
            self._live = False
            self.stateChanged.emit()

    def _on_camera_error(self, error, text):
        if error == QCamera.Error.NoError:
            return
        self._error = "La caméra ne répond pas (utilisée par une autre appli ?)"
        self._live = False
        self.stateChanged.emit()

    @Slot(QVideoFrame)
    def _on_frame(self, frame):
        if not frame.isValid():
            return
        self._frame = QVideoFrame(frame)
        if self.qml_sink is not None:
            self.qml_sink.setVideoFrame(frame)
        if not self._live:
            self._live = True
            self._error = ""
            self.stateChanged.emit()

    def attach(self, viewfinder):
        """Le viseur QML (VideoOutput) affiche les images reçues par notre propre récepteur."""
        self.qml_sink = viewfinder.property("videoSink")

    # --- Réglages du déclencheur -----------------------------------------------------------------
    @Slot(str)
    def setMode(self, mode):
        if self._recording or mode not in ("photo", "video", "portrait"):
            return
        if self.sourceKind == "phone" and mode != "photo":
            self.toast.emit("Avec le téléphone, seule la photo est possible")
            return
        if mode == "video" and not self.canRecord:
            self.toast.emit("Aucun format vidéo disponible sur cet ordinateur")
            return
        self._mode = mode
        self.stateChanged.emit()

    @Slot()
    def toggleFlash(self):
        self._flash = not self._flash
        self.toast.emit("Flash : l'écran s'illumine à la prise de vue" if self._flash else "Flash désactivé")
        self.stateChanged.emit()

    @Slot()
    def cycleTimer(self):
        self._timer = {0: 3, 3: 10, 10: 0}[self._timer]
        self.toast.emit(f"Minuteur : {self._timer} s" if self._timer else "Minuteur désactivé")
        self.stateChanged.emit()

    # --- Déclencheur -----------------------------------------------------------------------------
    @Slot()
    def shutter(self):
        if self._countdown:                       # second appui : on annule le compte à rebours
            self.countdown_timer.stop()
            self._countdown = 0
            self.stateChanged.emit()
            return
        if self._recording:
            self.recorder.stop()
            return
        if self._busy:
            return
        if self.sourceKind == "phone":
            self._phone_photo()
            return
        if not self._live:
            self.toast.emit("Aucune caméra trouvée" if not self._sources else "La caméra n'est pas prête")
            return
        if self._timer:
            self._countdown = self._timer
            self.countdown_timer.start()
            self.stateChanged.emit()
            return
        self._fire()

    def _tick(self):
        self._countdown -= 1
        if self._countdown <= 0:
            self.countdown_timer.stop()
            self._countdown = 0
            self._fire()
        self.stateChanged.emit()

    def _fire(self):
        if self._mode == "video":
            self._start_recording()
        elif self._flash:
            self.flashRequested.emit()            # l'écran devient blanc, puis on prend la photo
            self.flash_timer.start()
        else:
            self._capture_now()

    def _capture_now(self):
        frame = self._frame
        if frame is None or not frame.isValid():
            self.flashDone.emit()
            self.toast.emit("Pas d'image de la caméra")
            return
        img = frame.toImage()
        self.flashDone.emit()
        if img.isNull():
            self.toast.emit("Image illisible")
            return
        mode = self._mode
        path = unique(os.path.join(folder("photo"), f"{'Portrait' if mode == 'portrait' else 'Photo'} {stamp()}.jpg"))
        self._busy = True
        self.stateChanged.emit()

        def work():
            try:
                os.makedirs(os.path.dirname(path), exist_ok=True)
                out = portrait(img) if mode == "portrait" else img
                if not out.save(path, "JPG", 92):
                    raise OSError("enregistrement impossible")
                self._saved.emit(path, "")
            except Exception as e:  # noqa: BLE001 — message à l'écran
                self._saved.emit("", str(e))
        threading.Thread(target=work, daemon=True).start()

    @Slot(str, str)
    def _after_save(self, path, err):
        self._busy = False
        if err:
            self.toast.emit("Photo non enregistrée : " + err)
        else:
            self.captured.emit(path)
        self.refresh_gallery()
        self.stateChanged.emit()

    def _start_recording(self):
        fmt, ext = pick_video_format()
        if fmt is None:
            self.toast.emit("Aucun format vidéo disponible sur cet ordinateur")
            return
        path = unique(os.path.join(folder("video"), f"Vidéo {stamp()}{ext}"))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        self.recorder.setMediaFormat(fmt)
        self.recorder.setQuality(QMediaRecorder.HighQuality)
        self.recorder.setOutputLocation(QUrl.fromLocalFile(path))
        self._duration = 0
        self.recorder.record()

    def _on_recorder_state(self, state):
        was = self._recording
        self._recording = state == QMediaRecorder.RecordingState
        if was and not self._recording:
            loc = self.recorder.actualLocation().toLocalFile()
            if loc and os.path.exists(loc):
                self.captured.emit(loc)
            self.refresh_gallery()
        self.stateChanged.emit()

    def _on_duration(self, ms):
        self._duration = ms
        self.stateChanged.emit()

    def _on_recorder_error(self, error, text):
        self.toast.emit("Vidéo : " + (text or "erreur d'enregistrement"))

    # --- Téléphone : KDE Connect -----------------------------------------------------------------
    def _phone_photo(self):
        src = self._sources[self._source]
        path = unique(os.path.join(folder("photo"), f"Téléphone {stamp()}.jpg"))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        self._busy = True
        self.toast.emit(f"Prends la photo sur {src['name']}")
        self.stateChanged.emit()

        def work():
            try:
                subprocess.run(["kdeconnect-cli", "-d", src["id"], "--photo", path], capture_output=True,
                               timeout=15)
            except (OSError, subprocess.SubprocessError):
                pass
            # La photo arrive quand elle est prise sur le téléphone (2 minutes au plus)
            end = time.time() + 120
            size = -1
            while time.time() < end:
                if os.path.exists(path):
                    s = os.path.getsize(path)
                    if s > 0 and s == size:
                        self._saved.emit(path, "")
                        return
                    size = s
                time.sleep(1)
            self._saved.emit("", "le téléphone n'a pas envoyé de photo")
        threading.Thread(target=work, daemon=True).start()

    # --- Galerie ---------------------------------------------------------------------------------
    @Slot()
    def refresh_gallery(self):
        files = []
        for kind, exts in (("photo", IMAGE_EXT), ("video", VIDEO_EXT)):
            d = folder(kind)
            try:
                for e in os.scandir(d):
                    if e.is_file() and os.path.splitext(e.name)[1].lower() in exts:
                        files.append((e.stat().st_mtime, e.path, kind == "video"))
            except OSError:
                pass
        files.sort()
        last = files[-1] if files else (0, "", False)
        self._gallery = (len(files), last[1], last[2])
        self.galleryChanged.emit()

    @Slot()
    def openGallery(self):
        d = folder("photo") if not self._gallery[2] else folder("video")
        os.makedirs(d, exist_ok=True)
        files = os.path.join(HOME, ".local", "bin", "noth-files")
        if not (os.access(files, os.X_OK) and detach([files, d])):
            detach(["xdg-open", d])

    @Slot()
    def openLast(self):
        if self._gallery[1]:
            detach(["xdg-open", self._gallery[1]])

    def close(self):
        if self._recording:
            self.recorder.stop()
        self._stop_camera()


def main():
    os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Appareil photo")
    app.setOrganizationName("Noth OS")
    app.setDesktopFileName("org.nothos.camera")
    app.setWindowIcon(QIcon.fromTheme("camera-photo"))

    fonts = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(HERE))), "theme", "fonts")
    if os.path.isdir(fonts):
        for root, _dirs, names in os.walk(fonts):
            for n in names:
                if n.endswith(".ttf"):
                    QFontDatabase.addApplicationFont(os.path.join(root, n))

    engine = QQmlApplicationEngine(app)
    camera = Camera(test=os.environ.get("NOTH_CAMERA_TEST") == "1")
    camera.setParent(app)
    engine.rootContext().setContextProperty("camera", camera)
    engine.load(QUrl.fromLocalFile(os.path.join(HERE, os.environ.get("NOTH_CAMERA_QML", "Main.qml"))))
    if not engine.rootObjects():
        return 1
    win = engine.rootObjects()[0]
    camera.attach(win.findChild(QObject, "viewfinder"))
    app.aboutToQuit.connect(camera.close)

    test_script = os.environ.get("NOTH_CAMERA_SCRIPT")   # tests automatiques
    if test_script:
        import runpy
        runpy.run_path(test_script, init_globals={"app": app, "camera": camera, "win": win})

    code = app.exec()
    engine.deleteLater()
    return code


if __name__ == "__main__":
    sys.exit(main())
