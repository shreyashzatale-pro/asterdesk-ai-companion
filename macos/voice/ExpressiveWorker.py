#!/usr/bin/env python3
"""Private offline speech worker; no user voice cloning or online inference."""
import json, os, sys, wave
from pathlib import Path
os.environ["HF_HUB_OFFLINE"] = "1"
os.environ["HF_DATASETS_OFFLINE"] = "1"
LANGS = {"en":"English","zh":"Chinese","ja":"Japanese","ko":"Korean","de":"German","fr":"French","ru":"Russian","pt":"Portuguese","es":"Spanish","it":"Italian"}
SPEAKERS = {"nova":"Serena","aster":"Vivian","mira":"Sohee","lyra":"Ono_Anna"}
STYLES = {
    "happy":"Bright, relaxed, gently smiling, conversational.",
    "excited":"Delighted and energetic without shouting.",
    "shy":"Soft, slightly bashful, with natural little pauses.",
    "affectionate":"Warm, kind, soft, with a gentle smile.",
    "flustered":"A little surprised and bashful, but composed.",
    "concerned":"Genuinely gentle, clear, serious and reassuring.",
    "sad":"Quiet and sympathetic, slower, without melodrama.",
    "crying":"Soft and subdued, sympathetic, clearly articulated.",
    "angry":"Firm, clear and restrained, not shouting.",
    "surprised":"Briefly surprised, animated and then relaxed.",
    "thinking":"Thoughtful, slightly slower, with natural pauses.",
    "sleepy":"Soft, slow, relaxed, articulate.",
    "quiet":"Calm, soft and gentle, not whispered.",
    "calm":"Warm, relaxed, intimate conversational distance, natural pacing."
}
def main():
    import numpy as np
    from mlx_audio.tts.utils import load_model
    base, job = Path(sys.argv[1]), Path(sys.argv[2])
    d=json.loads(job.read_text())
    text=d["text"].strip()
    if not 0<len(text)<=380 or d["language"] not in LANGS:
        raise ValueError("Unsupported text or language")
    model=load_model(str(base/"model"))
    # Preset voices, not a voice copied from a reel.
    results=model.generate_custom_voice(text=text,speaker=SPEAKERS.get(d["character"],"Serena"),
        language=LANGS[d["language"]],
        instruct=STYLES.get(d.get("mood"),STYLES["calm"])+" Speak like a natural everyday conversation. Clear consonants, varied intonation. No theatrical acting.")
    chunks=[]
    for result in results:
        a=np.asarray(result.audio,dtype=np.float32).reshape(-1)
        if not np.isfinite(a).all():raise ValueError("invalid audio")
        chunks.append(a)
    if not chunks:raise ValueError("no voice produced")
    samples=np.concatenate(chunks)
    sr=int(model.sample_rate)
    if not 0.2*sr<=len(samples)<=75*sr:raise ValueError("invalid duration")
    # Conservative peak normalization, no fake pitch shifts.
    peak=max(float(np.max(np.abs(samples))),0.001)
    samples=np.clip(samples*min(1.2,0.90/peak),-1,1)
    tmp=job.parent/"speech.partial.wav"
    with wave.open(str(tmp),"wb") as f:
        f.setnchannels(1);f.setsampwidth(2);f.setframerate(sr)
        f.writeframes((samples*32767).astype("<i2").tobytes())
    os.replace(tmp,job.parent/"speech.wav")
if __name__=="__main__":main()
