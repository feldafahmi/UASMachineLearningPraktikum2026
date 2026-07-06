"""
Generate golden fixtures for the Flutter deployment.

Mirrors src/train_eval.py preprocessing EXACTLY (same SEED, same steps), pulls a
handful of RAW test rows (original categorical strings + raw numeric values,
pre-scaling), then runs the exported MLP.tflite to record the expected output.

Emits outputs/models/golden_fixtures.json with, per row:
  - inputs         : raw values a Flutter form would collect (numeric + categorical strings)
  - expected_vector: the 56-length scaled feature vector fed to the model
  - expected_prob  : sigmoid output of MLP.tflite
  - expected_pred  : 1 if prob >= MLP threshold else 0

The Flutter golden test asserts its Dart preprocessor reproduces expected_vector
(pure math, no native deps) — guaranteeing Dart preprocessing == Python.

Run:  python src/make_golden_fixture.py
"""
import os, json, numpy as np, pandas as pd, tensorflow as tf
from sklearn.model_selection import train_test_split

SEED = 42
np.random.seed(SEED); tf.random.set_seed(SEED)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "data", "telematics.csv")
MOD  = os.path.join(ROOT, "outputs", "models")

# ---- reproduce train_eval preprocessing up to the split ----
df = pd.read_csv(DATA)
df["ClaimYN"] = (df["NB_Claim"] >= 1).astype(int)
TARGET, LEAK = "ClaimYN", ["NB_Claim", "AMT_Claim"]
df["Car.age"] = df["Car.age"].clip(lower=0)                     # cleaning rule

cat_cols = ["Insured.sex", "Marital", "Car.use", "Region"]
num_cols = [c for c in df.columns if c not in cat_cols + LEAK + [TARGET]]

df_enc = pd.get_dummies(df[cat_cols], prefix=cat_cols)
X_all = pd.concat([df[num_cols], df_enc], axis=1).astype("float32")  # keeps df index
y_all = df[TARGET].values
feature_names = X_all.columns.tolist()

X_tr, X_tmp, y_tr, y_tmp = train_test_split(
    X_all, y_all, test_size=0.30, stratify=y_all, random_state=SEED)
X_va, X_te, y_va, y_te = train_test_split(
    X_tmp, y_tmp, test_size=0.50, stratify=y_tmp, random_state=SEED)
# NOTE: the split above is used ONLY to pick genuine test-set rows.

# ---- load the deployed model + its contract ----
# Scale with the SHIPPED scaler params (preprocessing.json), NOT a fresh fit.
# MLP.tflite is matched to this contract; a re-fit scaler drifts slightly and
# would make the fixture inconsistent with what the Flutter app computes.
prep = json.load(open(os.path.join(MOD, "preprocessing.json")))
thr  = prep["thresholds"]["MLP"]
scaler_mean  = prep["scaler_mean"]
scaler_scale = prep["scaler_scale"]
interp = tf.lite.Interpreter(model_path=os.path.join(MOD, "MLP.tflite"))
interp.allocate_tensors()
in_d, out_d = interp.get_input_details()[0], interp.get_output_details()[0]

def scale_row(idx):
    row = X_all.loc[idx].copy()
    for c in num_cols:                       # exactly what the Dart preprocessor does
        row[c] = (row[c] - scaler_mean[c]) / scaler_scale[c]
    return row[feature_names].values.astype("float32")

def tflite_prob(vec):
    interp.set_tensor(in_d["index"], vec.reshape(1, -1).astype("float32"))
    interp.invoke()
    return float(interp.get_tensor(out_d["index"]).ravel()[0])

# ---- pick diverse test rows: some positives, some negatives, varied prob ----
te_idx = list(X_te.index)
pos = [i for i in te_idx if y_all[X_all.index.get_loc(i)] == 1][:4]
neg = [i for i in te_idx if y_all[X_all.index.get_loc(i)] == 0][:4]
chosen = pos + neg

fixtures = []
for idx in chosen:
    vec = scale_row(idx)
    prob = tflite_prob(vec)
    raw_num = {c: float(df.at[idx, c]) for c in num_cols}
    raw_cat = {c: str(df.at[idx, c]) for c in cat_cols}
    fixtures.append({
        "row_index": int(idx),
        "inputs": {"numeric": raw_num, "categorical": raw_cat},
        "expected_vector": [round(float(v), 6) for v in vec],
        "expected_prob": round(prob, 6),
        "expected_pred": int(prob >= thr),
        "actual_label": int(df.at[idx, TARGET]),
    })

out = {
    "model": "MLP.tflite",
    "threshold": thr,
    "feature_order": feature_names,
    "n_features": len(feature_names),
    "note": "expected_vector is the scaled input to the model; Dart preprocessor must reproduce it.",
    "fixtures": fixtures,
}
path = os.path.join(MOD, "golden_fixtures.json")
json.dump(out, open(path, "w"), indent=2)
print(f"[OK] wrote {len(fixtures)} fixtures -> {path}")
for f in fixtures:
    print(f"  row {f['row_index']:>6}  actual={f['actual_label']}  "
          f"prob={f['expected_prob']:.4f}  pred={f['expected_pred']}")
