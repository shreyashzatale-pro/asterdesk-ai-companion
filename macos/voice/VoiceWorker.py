#!/usr/bin/env python3
"""Offline original character speech. No network/API calls or audio logs."""
import json, math, os, sys, wave, re
from pathlib import Path

VOICES = {
    "en": {"aster":"af_heart","nova":"af_bella","mira":"af_nicole","lyra":"af_sarah"},
    "hi": {"aster":"hf_alpha","nova":"hf_beta","mira":"hf_alpha","lyra":"hf_beta"},
}

def split_text(text, limit=220):
    # Split at natural punctuation where possible, and at word boundaries otherwise.
    text = re.sub(r"\s+", " ", text).strip()
    chunks = []
    while len(text) > limit:
        window = text[:limit+1]
        ends = [m.end() for m in re.finditer(r"[.!?।…][\s]+|[,;:][\s]+", window)]
        cut = max([x for x in ends if x >= 45], default=window.rfind(" "))
        if cut < 1: cut = limit
        chunks.append(text[:cut].strip())
        text = text[cut:].strip()
    if text: chunks.append(text)
    return chunks

class SpeedDtypeSession:
    """Adapt the speed tensor to the actual ONNX input type."""
    def __init__(self, session):
        self.session = session
        self.speed_type = next(
            (item.type for item in session.get_inputs() if item.name == "speed"), None
        )
    def __getattr__(self, name):
        return getattr(self.session, name)
    def run(self, output_names, input_feed, *args, **kwargs):
        if self.speed_type == "tensor(float)" and "speed" in input_feed:
            import numpy as np
            input_feed = dict(input_feed)
            input_feed["speed"] = np.asarray(input_feed["speed"], dtype=np.float32)
        return self.session.run(output_names, input_feed, *args, **kwargs)

def render(base, job):
    # Delay imports so the pure text helpers can be tested without the runtime.
    import numpy as np
    from kokoro_onnx import Kokoro
    root = Path(base)
    path = Path(job)
    data = json.loads(path.read_text(encoding="utf-8"))
    text = str(data["text"]).strip()
    if not text or len(text) > 1600:
        raise ValueError("Neural speech length outside supported range")
    lang = data["language"]
    voices = VOICES[lang]
    voice = voices.get(data["character"], voices["aster"])
    speed = float(data["speed"])
    if not math.isfinite(speed): raise ValueError("Invalid speed")
    speed = max(.80,min(1.12,speed))
    os.environ.setdefault("OMP_NUM_THREADS","2")
    os.environ.setdefault("OPENBLAS_NUM_THREADS","2")
    # No recording or cloud requests. CPU-only portable ONNX runtime.
    os.environ["ONNX_PROVIDER"]="CPUExecutionProvider"
    model=Kokoro(str(root/"kokoro-v1.0.int8.onnx"), str(root/"voices-v1.0.bin"))
    if hasattr(model, "sess"):
        model.sess = SpeedDtypeSession(model.sess)
    result = []
    rate = 0
    for chunk in split_text(text):
        samples, sr = model.create(chunk, voice=voice, speed=speed,
                                   lang="en-us" if lang=="en" else "hi")
        x=np.asarray(samples,dtype=np.float32).reshape(-1)
        if not len(x) or not np.isfinite(x).all() or (rate and rate != sr):
            raise RuntimeError("Invalid generated audio")
        rate=int(sr)
        result.append(x)
        result.append(np.zeros(int(rate*.10),dtype=np.float32))
    if not result or rate<8000: raise RuntimeError("No audio")
    audio=np.concatenate(result)
    peak=float(np.max(np.abs(audio)))
    if peak<.0001: raise RuntimeError("Silent result")
    # Avoid clipping; preserve the model's own volume dynamics.
    audio=audio*min(1.0,.95/peak)
    out=path.parent/"speech.wav"
    temp=path.parent/"speech.tmp"
    with wave.open(str(temp),"wb") as f:
        f.setnchannels(1);f.setsampwidth(2);f.setframerate(rate)
        f.writeframes((np.clip(audio,-1,1)*32767).astype("<i2").tobytes())
    os.replace(temp,out)

if __name__=="__main__":
    render(sys.argv[1],sys.argv[2])
