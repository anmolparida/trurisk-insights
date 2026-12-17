"""Put AI model files into the image.

1. Download real Hugging Face models into the standard HF cache layout
   (/root/.cache/huggingface/hub/models--org--name/...). Fails the build if
   none download, unless ALLOW_OFFLINE=true.
2. Always write synthetic .safetensors and .gguf files into /models.
"""
import os
import struct
import sys

import numpy as np
from safetensors.numpy import save_file

repos = (sys.argv[1] if len(sys.argv) > 1 else "sentence-transformers/all-MiniLM-L6-v2").split()
out = sys.argv[2] if len(sys.argv) > 2 else "/models"
os.makedirs(out, exist_ok=True)

ok = 0
try:
    from huggingface_hub import snapshot_download

    for repo in repos:
        try:
            path = snapshot_download(
                repo_id=repo,
                allow_patterns=["*.json", "*.txt", "*.safetensors", "*.model", "tokenizer*"],
            )
            print(f"downloaded {repo} -> {path}")
            ok += 1
        except Exception as e:
            print(f"HF download failed for {repo}: {e}")
except ImportError as e:
    print(f"huggingface_hub missing: {e}")

if ok == 0 and os.getenv("ALLOW_OFFLINE", "false") != "true":
    sys.exit("No Hugging Face model downloaded. Fix network or build with --build-arg ALLOW_OFFLINE=true")

rng = np.random.default_rng(7)
tensors = {
    "transformer.wte.weight": rng.standard_normal((512, 1024), dtype=np.float32),
    "transformer.h.0.attn.c_attn.weight": rng.standard_normal((1024, 512), dtype=np.float32),
}
save_file(tensors, os.path.join(out, "lab-model.safetensors"), metadata={"format": "pt"})
with open(os.path.join(out, "lab-model-q4.gguf"), "wb") as f:
    f.write(b"GGUF" + struct.pack("<I", 3) + struct.pack("<Q", 0) + struct.pack("<Q", 0))
    f.write(os.urandom(2 * 1024 * 1024))
print(f"synthetic models in {out}: {sorted(os.listdir(out))}")
