"""
Re-export MLP.keras to a MAXIMALLY COMPATIBLE float32 .tflite.

The pipeline exports with `Optimize.DEFAULT` (dynamic-range int8 quantization).
When converted by a very new TF (2.21) and run by an older bundled TFLite runtime
(tflite_flutter on-device), the quantized op versions can be too new -> the device
fails with "Unable to create interpreter".

Plain float32 conversion uses the lowest builtin op versions and the widest runtime
compatibility, at a tiny size cost (model is ~kilobytes). Weights are identical, so
the deployment stays matched to preprocessing.json.

Run:  python src/export_tflite_compat.py
"""
import os, sys, json, numpy as np, tensorflow as tf

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOD  = os.path.join(ROOT, "outputs", "models")
KERAS = os.path.join(MOD, "MLP.keras")
OUT   = os.path.join(MOD, "MLP.tflite")

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from models import build_mlp

# The saved .keras was written by a newer Keras and won't fully deserialize here,
# so rebuild the identical architecture and load ONLY the weights (topology match).
n_features = len(json.load(open(os.path.join(MOD, "preprocessing.json")))["feature_order"])
model = build_mlp(n_features)
model.load_weights(KERAS)
print(f"[LOAD] rebuilt MLP({n_features}) and loaded weights from {os.path.basename(KERAS)}")
conv = tf.lite.TFLiteConverter.from_keras_model(model)
# NO optimizations -> plain float32, lowest op versions, widest compatibility.
conv.target_spec.supported_ops = [tf.lite.OpsSet.TFLITE_BUILTINS]
tfl = conv.convert()

with open(OUT, "wb") as f:
    f.write(tfl)
print(f"[OK] wrote float32 model -> {OUT} ({len(tfl)/1024:.1f} KB)")

# sanity: load with the tflite interpreter and run one row
interp = tf.lite.Interpreter(model_path=OUT)
interp.allocate_tensors()
ind, outd = interp.get_input_details()[0], interp.get_output_details()[0]
print(f"[CHECK] input {ind['shape']} {ind['dtype']}  ->  output {outd['shape']} {outd['dtype']}")
x = np.zeros((1, ind['shape'][1]), dtype="float32")
interp.set_tensor(ind["index"], x); interp.invoke()
print(f"[CHECK] forward OK, sample prob(zeros)={float(interp.get_tensor(outd['index']).ravel()[0]):.4f}")
