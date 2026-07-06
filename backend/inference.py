"""
NumPy-only inference for the driver-risk MLP models. No TensorFlow — loads the
dumped weights (.npz) + architecture (arch.json) and replays the forward pass,
plus the same preprocessing as the pipeline / the Flutter app (from the shipped
contract JSON). Verified byte-compatible with the .tflite via golden fixtures.
"""
import os
import json
import numpy as np

MODELS_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "models")


class ModelRunner:
    """Loads every deployment mode once; reuse across requests."""

    def __init__(self, models_dir=MODELS_DIR):
        self.dir = models_dir
        manifest = json.load(open(os.path.join(models_dir, "backend_modes.json")))
        self.modes = {}
        for m in manifest["modes"]:
            weights = np.load(os.path.join(models_dir, m["weights"]))
            self.modes[m["id"]] = {
                "arch": json.load(open(os.path.join(models_dir, m["arch"]))),
                "w": {k: weights[k].astype(np.float64) for k in weights.files},
                "contract": json.load(open(os.path.join(models_dir, m["contract"]))),
            }

    def mode_ids(self):
        return list(self.modes.keys())

    # ---- preprocessing (mirror of src/train_eval.py & the Dart preprocessor) ----
    def _vectorize(self, contract, numeric, categorical):
        mean, scale = contract["scaler_mean"], contract["scaler_scale"]
        num_set = set(contract["numeric_features"])
        vec = []
        for f in contract["feature_order"]:
            if f in num_set:
                x = float(numeric.get(f, mean.get(f, 0.0)))
                if f == "Car.age" and x < 0:        # cleaning rule
                    x = 0.0
                vec.append((x - mean[f]) / scale[f])
            else:                                    # one-hot column "Col_Value"
                col, val = f.rsplit("_", 1)
                vec.append(1.0 if str(categorical.get(col)) == val else 0.0)
        return np.array(vec, dtype=np.float64)

    # ---- forward pass ----
    def _forward(self, arch, w, x):
        for op in arch:
            if op["type"] == "dense":
                x = x @ w[op["kernel"]] + w[op["bias"]]
                act = op["activation"]
                if act == "relu":
                    x = np.maximum(x, 0.0)
                elif act == "sigmoid":
                    x = 1.0 / (1.0 + np.exp(-x))
                elif act not in ("linear", None):
                    raise ValueError(f"unsupported activation: {act}")
            elif op["type"] == "batchnorm":
                x = op_bn(op, w, x)
            else:
                raise ValueError(f"unsupported op: {op['type']}")
        return x

    def predict(self, mode_id, numeric, categorical):
        if mode_id not in self.modes:
            raise KeyError(mode_id)
        m = self.modes[mode_id]
        vec = self._vectorize(m["contract"], numeric or {}, categorical or {})
        out = self._forward(m["arch"], m["w"], vec)
        prob = float(np.ravel(out)[0])
        threshold = float(next(iter(m["contract"]["thresholds"].values())))
        return {
            "probability": prob,
            "threshold": threshold,
            "is_risky": prob >= threshold,
            "label": "Berisiko" if prob >= threshold else "Tidak Berisiko",
            "mode": mode_id,
            "n_features": len(m["contract"]["feature_order"]),
        }

    def vectorize(self, mode_id, numeric, categorical):
        """Exposed for tests: the scaled input vector for a mode."""
        return self._vectorize(self.modes[mode_id]["contract"], numeric, categorical)


def op_bn(op, w, x):
    g, be = w[op["gamma"]], w[op["beta"]]
    mm, mv = w[op["mean"]], w[op["var"]]
    return g * (x - mm) / np.sqrt(mv + op["epsilon"]) + be
