"""Long-running 'inference' process: loads the model with an AI library and keeps it in memory.

Gives the runtime sensor a live process with AI libraries loaded and a model file opened.
"""
import os
import time

from safetensors.numpy import load_file

import glob
path = os.getenv("MODEL_PATH") or next(iter(sorted(glob.glob(
    "/root/.cache/huggingface/hub/models--sentence-transformers--all-MiniLM-L6-v2/snapshots/*/model.safetensors"))),
    "/models/lab-model.safetensors")
while True:
    try:
        weights = load_file(path)
        print(f"[model-worker] loaded {path}: {sum(v.size for v in weights.values())} params", flush=True)
    except Exception as e:
        print(f"[model-worker] {e}", flush=True)
    time.sleep(int(os.getenv("MODEL_RELOAD_SECONDS", "900")))
