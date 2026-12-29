"""Portable, dependency-free release checks. Not a replacement for Mac/Android builds."""
import ast
import importlib.util
import pathlib
import plistlib
import re
import subprocess
import sys
import types
import xml.etree.ElementTree as ET

root = pathlib.Path(__file__).resolve().parents[1]
mac = root / "macos"
android = root / "android"
plist = plistlib.loads((mac / "Info.plist").read_bytes())
assert plist["CFBundleShortVersionString"] == "5.4"
assert plist["CFBundleVersion"] == "54"
assert plist["CFBundleIdentifier"] == "com.shreyash.asterdesk"
assert plist["LSMinimumSystemVersion"] == "13.0"
manifest = ET.parse(android / "AndroidManifest.xml").getroot()
assert manifest.attrib["package"] == "com.shreyash.astermobile"
src = (mac / "Sources/main.swift").read_text()
for marker in ("didMigrateMotion51", "NativeWindowControl", "didMigrateAutonomy53", "AgentRules54",
               "private let expressiveVoice=ExpressiveVoice()", "SharedMemory.record",
               '"automaticScreen50":false', '"desktopAgent54":false', '"macActions":false'):
    assert marker in src, marker
build = (mac / "Install.command").read_text()
for file in (mac / "Sources").glob("*.swift"):
    assert f'"$ROOT/Sources/{file.name}"' in build, file
for char in ("aster", "nova", "mira", "lyra"):
    for suffix in ("", "-stand", "-walk", "-blink", "-talk", "-gestures", "-motion"):
        image = mac / "Resources" / (char + suffix + ".png")
        assert image.read_bytes()[:8] == b"\x89PNG\r\n\x1a\n", image
    for suffix in ("", "-stand", "-walk", "-blink", "-talk"):
        image = android / "assets" / (char + suffix + ".webp")
        data = image.read_bytes()
        assert data[:4] == b"RIFF" and data[8:12] == b"WEBP", image
for file in root.rglob("*"):
    if not file.is_file():
        continue
    assert file.stat().st_size < 100_000_000, file
    assert file.suffix not in (".p12", ".jks", ".keystore", ".pem", ".apk", ".onnx", ".gguf", ".safetensors"), file
    if file.suffix == ".py":
        ast.parse(file.read_text(), filename=str(file))
    if file.suffix in (".command", ".sh"):
        subprocess.run(["bash", "-n", str(file)], check=True)
    if file.suffix in (".py", ".swift", ".java", ".sh", ".command", ".xml", ".plist", ".md", ".yml"):
        text = file.read_text()
        assert not re.search(r"-----BEGIN [A-Z ]*PRIVATE KEY-----|sk-(?:proj-)?[A-Za-z0-9_-]{24,}|/Users/[A-Za-z][A-Za-z0-9_-]+/", text), file
print("PASS: release version, integrated Mac features, source list, asset headers, package metadata, file sizes, shell/Python syntax and obvious-secret scan.")

# Mock the exact ONNX input mismatch previously reported by the installer.
# No network, weights or actual audio synthesis are used by this unit test.
worker_path = mac / "voice/VoiceWorker.py"
spec = importlib.util.spec_from_file_location("voiceworker", worker_path)
worker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(worker)
class FakeSession:
    def __init__(self, input_type): self.input_type = input_type
    def get_inputs(self): return [types.SimpleNamespace(name="speed", type=self.input_type)]
    def run(self, _, inputs, *args, **kw): return inputs
old_numpy = sys.modules.get("numpy")
fake_dtype = object()
sys.modules["numpy"] = types.SimpleNamespace(float32=fake_dtype, asarray=lambda value, dtype: (value, dtype))
try:
    original = {"speed": [1], "input_ids": [42]}
    out = worker.SpeedDtypeSession(FakeSession("tensor(float)")).run(None, original)
    assert out["speed"] == ([1], fake_dtype) and original["speed"] == [1]
    assert out["input_ids"] == original["input_ids"]
    assert worker.SpeedDtypeSession(FakeSession("tensor(int32)")).run(None, original) == original
finally:
    if old_numpy is None: sys.modules.pop("numpy", None)
    else: sys.modules["numpy"] = old_numpy
assert all(len(chunk) <= 221 for chunk in worker.split_text("Hello there. " * 100))
print("PASS: mock ONNX speed dtype adaptation and text chunking; not actual TTS inference.")
