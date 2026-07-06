"""
Dump both deployed models' weights to NumPy .npz + a tiny arch JSON, and copy
the contracts into backend/models/. This lets the Flask backend run inference
with **NumPy only** — no TensorFlow (too heavy for cPanel shared hosting), and
byte-compatible with the on-device .tflite (verified against golden fixtures).

The .keras files were written by a newer Keras and won't fully deserialize, so
we rebuild the architecture (src/models.py) and load weights by topology.

Run:  python src/export_weights.py
"""
import os, sys, json, shutil, numpy as np, tensorflow as tf

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from models import build_mlp

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOD  = os.path.join(ROOT, "outputs", "models")
OUT  = os.path.join(ROOT, "backend", "models")
os.makedirs(OUT, exist_ok=True)

# (id, keras file, contract file, golden fixtures file)
VARIANTS = [
    ("lengkap", "MLP.keras",      "preprocessing.json",      "golden_fixtures.json"),
    ("cepat",   "MLP_fast.keras", "preprocessing_fast.json", "golden_fixtures_fast.json"),
]

def dump(model, weights_path, arch_path):
    arch, arrays = [], {}
    for i, layer in enumerate(model.layers):
        cn = layer.__class__.__name__
        if cn in ("InputLayer", "Dropout"):
            continue
        if cn == "Dense":
            w, b = layer.get_weights()
            arrays[f"L{i}_k"], arrays[f"L{i}_b"] = w, b
            arch.append({"type": "dense", "kernel": f"L{i}_k", "bias": f"L{i}_b",
                         "activation": layer.get_config()["activation"]})
        elif cn == "BatchNormalization":
            g, be, mm, mv = layer.get_weights()
            arrays[f"L{i}_g"], arrays[f"L{i}_be"] = g, be
            arrays[f"L{i}_m"], arrays[f"L{i}_v"] = mm, mv
            arch.append({"type": "batchnorm", "gamma": f"L{i}_g", "beta": f"L{i}_be",
                         "mean": f"L{i}_m", "var": f"L{i}_v", "epsilon": float(layer.epsilon)})
        else:
            raise SystemExit(f"unsupported layer for numpy export: {cn}")
    np.savez(weights_path, **arrays)
    json.dump(arch, open(arch_path, "w"), indent=2)
    return arch

manifest = {"modes": []}
for mode_id, keras_file, contract_file, fixtures_file in VARIANTS:
    contract = json.load(open(os.path.join(MOD, contract_file)))
    n = len(contract["feature_order"])
    model = build_mlp(n)
    model.load_weights(os.path.join(MOD, keras_file))
    wpath = os.path.join(OUT, f"{mode_id}_weights.npz")
    apath = os.path.join(OUT, f"{mode_id}_arch.json")
    arch = dump(model, wpath, apath)
    shutil.copy(os.path.join(MOD, contract_file), os.path.join(OUT, contract_file))
    shutil.copy(os.path.join(MOD, fixtures_file), os.path.join(OUT, fixtures_file))
    manifest["modes"].append({"id": mode_id, "weights": f"{mode_id}_weights.npz",
                              "arch": f"{mode_id}_arch.json", "contract": contract_file,
                              "fixtures": fixtures_file, "n_features": n})
    print(f"[DUMP] {mode_id:8s} n={n:2d}  layers={len(arch)}  -> {os.path.basename(wpath)}")

json.dump(manifest, open(os.path.join(OUT, "backend_modes.json"), "w"), indent=2)
print(f"[OK] backend model assets -> {OUT}")
