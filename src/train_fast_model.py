"""
Train a lean "Mode Cepat" model on a SELECTED subset of features and export it
alongside the full "Mode Lengkap" model, for a two-mode Flutter deployment.

Feature selection (Mutual Information + ANOVA F-test, fit on TRAIN only) ranks
the 56 encoded features; the top-K are kept. Per notebook 04 this trades a bit
of F1 for a much smaller input surface — exactly the point of a "fast" mode.

Everything stays matched: the fast model, its scaler, threshold, and feature
order are written together. Then golden fixtures (reusing the same driver rows
as the full model) and a modes.json manifest are produced, and all assets are
copied into the Flutter app.

Run:  python src/train_fast_model.py            (default K=28)
      FAST_K=20 python src/train_fast_model.py
"""
import os, sys, json, shutil, numpy as np, pandas as pd, tensorflow as tf
from tensorflow.keras.callbacks import EarlyStopping
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler
from sklearn.feature_selection import mutual_info_classif, f_classif
from sklearn.metrics import (accuracy_score, precision_score, recall_score,
                             f1_score, roc_auc_score, matthews_corrcoef,
                             precision_recall_curve)
from imblearn.over_sampling import SMOTE

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from models import build_mlp

SEED = 42
K = int(os.environ.get("FAST_K", "28"))
np.random.seed(SEED); tf.random.set_seed(SEED)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "data", "telematics.csv")
MOD  = os.path.join(ROOT, "outputs", "models")
APP_ASSETS = os.path.join(ROOT, "flutter_app", "assets", "model")

def banner(t): print("\n" + "=" * 68 + f"\n {t}\n" + "=" * 68)

# =============================================================== preprocessing
banner(f"MODE CEPAT — feature selection top-{K} + retrain")
df = pd.read_csv(DATA)
df["ClaimYN"] = (df["NB_Claim"] >= 1).astype(int)
TARGET, LEAK = "ClaimYN", ["NB_Claim", "AMT_Claim"]
df["Car.age"] = df["Car.age"].clip(lower=0)

cat_cols = ["Insured.sex", "Marital", "Car.use", "Region"]
num_cols = [c for c in df.columns if c not in cat_cols + LEAK + [TARGET]]
df_enc = pd.get_dummies(df[cat_cols], prefix=cat_cols)
cat_feat = df_enc.columns.tolist()
X_all = pd.concat([df[num_cols], df_enc], axis=1).astype("float32")
y_all = df[TARGET].values
full_order = X_all.columns.tolist()

X_tr, X_tmp, y_tr, y_tmp = train_test_split(
    X_all, y_all, test_size=0.30, stratify=y_all, random_state=SEED)
X_va, X_te, y_va, y_te = train_test_split(
    X_tmp, y_tmp, test_size=0.50, stratify=y_tmp, random_state=SEED)

# =============================================================== selection (train-only)
banner("Ranking fitur: Mutual Information + ANOVA F (fit di TRAIN)")
mi = mutual_info_classif(X_tr.values, y_tr, random_state=SEED)
f_stat, _ = f_classif(X_tr.values, y_tr)
f_stat = np.nan_to_num(f_stat)
# average of the two descending ranks -> lower is better
rank_mi = pd.Series(-mi, index=full_order).rank()
rank_f  = pd.Series(-f_stat, index=full_order).rank()
combined = (rank_mi + rank_f) / 2
selected = combined.sort_values().index[:K].tolist()
# keep original column order for stability
selected = [c for c in full_order if c in selected]
sel_num = [c for c in selected if c in num_cols]
sel_cat = [c for c in selected if c in cat_feat]
sel_categories = sorted({c.rsplit("_", 1)[0] for c in sel_cat})
print(f"[SELECT] {K} fitur terpilih ({len(sel_num)} numerik + {len(sel_cat)} one-hot)")
print(f"[SELECT] top-8: {selected[:8]}")

# =============================================================== transform + SMOTE
scaler = StandardScaler().fit(X_tr[sel_num]) if sel_num else None
def prep(Xdf):
    X = Xdf[selected].copy()
    if sel_num:
        X[sel_num] = scaler.transform(X[sel_num])
    return X.values.astype("float32")
Xtr, Xva, Xte = prep(X_tr), prep(X_va), prep(X_te)
Xtr_res, ytr_res = SMOTE(random_state=SEED).fit_resample(Xtr, y_tr)

# =============================================================== train
banner("Melatih MLP pada fitur terpilih")
tf.keras.backend.clear_session(); tf.random.set_seed(SEED)
model = build_mlp(len(selected))
model.compile(optimizer=tf.keras.optimizers.Adam(1e-3), loss="binary_crossentropy",
              metrics=["accuracy", tf.keras.metrics.AUC(name="auc")])
es = EarlyStopping(monitor="val_auc", mode="max", patience=8,
                   restore_best_weights=True, verbose=0)
model.fit(Xtr_res, ytr_res, validation_data=(Xva, y_va),
          epochs=60, batch_size=512, callbacks=[es], verbose=0)

# threshold on validation (max F1)
pv = model.predict(Xva, verbose=0).ravel()
prec, rec, thr = precision_recall_curve(y_va, pv)
f1s = 2 * prec * rec / (prec + rec + 1e-9)
threshold = float(thr[np.argmax(f1s[:-1])])

pt = model.predict(Xte, verbose=0).ravel()
yp = (pt >= threshold).astype(int)
metrics = dict(
    accuracy=accuracy_score(y_te, yp), precision=precision_score(y_te, yp, zero_division=0),
    recall=recall_score(y_te, yp, zero_division=0), f1=f1_score(y_te, yp, zero_division=0),
    auc=roc_auc_score(y_te, pt), mcc=matthews_corrcoef(y_te, yp))
print(f"[FAST ] F1={metrics['f1']:.4f} AUC={metrics['auc']:.4f} MCC={metrics['mcc']:.4f} "
      f"thr={threshold:.3f}")

# =============================================================== export keras + tflite (float32)
model.save(os.path.join(MOD, "MLP_fast.keras"))   # for weight dump (backend inference)
conv = tf.lite.TFLiteConverter.from_keras_model(model)
conv.target_spec.supported_ops = [tf.lite.OpsSet.TFLITE_BUILTINS]
tfl = conv.convert()
with open(os.path.join(MOD, "MLP_fast.tflite"), "wb") as f:
    f.write(tfl)
print(f"[TFLITE] MLP_fast.tflite = {len(tfl)/1024:.1f} KB")

# =============================================================== contract
prep_json = {
    "feature_order": selected,
    "numeric_features": sel_num,
    "categorical_onehot": sel_cat,
    "scaler_mean": {c: float(m) for c, m in zip(sel_num, scaler.mean_)} if sel_num else {},
    "scaler_scale": {c: float(s) for c, s in zip(sel_num, scaler.scale_)} if sel_num else {},
    "categorical_values": {c: sorted(df[c].unique().tolist()) for c in sel_categories},
    "cleaning_rules": {"Car.age": "clip negatif ke 0"},
    "best_model": "MLP_fast",
    "thresholds": {"MLP_fast": threshold},
}
json.dump(prep_json, open(os.path.join(MOD, "preprocessing_fast.json"), "w"), indent=2)

# =============================================================== golden fixtures (reuse full rows)
banner("Golden fixtures (mode cepat) — reuse baris driver dari model penuh")
full_fx = json.load(open(os.path.join(MOD, "golden_fixtures.json")))["fixtures"]
interp = tf.lite.Interpreter(model_path=os.path.join(MOD, "MLP_fast.tflite"))
interp.allocate_tensors()
ind, outd = interp.get_input_details()[0], interp.get_output_details()[0]

def scale_vec(raw_num, raw_cat):
    vec = []
    for f in selected:
        if f in sel_num:
            vec.append((raw_num[f] - prep_json["scaler_mean"][f]) / prep_json["scaler_scale"][f])
        else:
            col, val = f.rsplit("_", 1)
            vec.append(1.0 if raw_cat.get(col) == val else 0.0)
    return np.array(vec, dtype="float32")

fast_fx = []
for fx in full_fx:
    rn = {k: float(v) for k, v in fx["inputs"]["numeric"].items()}
    rc = {k: str(v) for k, v in fx["inputs"]["categorical"].items()}
    vec = scale_vec(rn, rc)
    interp.set_tensor(ind["index"], vec.reshape(1, -1)); interp.invoke()
    prob = float(interp.get_tensor(outd["index"]).ravel()[0])
    fast_fx.append({**fx,
                    "expected_vector": [round(float(v), 6) for v in vec],
                    "expected_prob": round(prob, 6),
                    "expected_pred": int(prob >= threshold)})
json.dump({"model": "MLP_fast.tflite", "threshold": threshold,
           "feature_order": selected, "n_features": len(selected),
           "note": "reuses full-model driver rows; expected_vector is the fast scaled input.",
           "fixtures": fast_fx},
          open(os.path.join(MOD, "golden_fixtures_fast.json"), "w"), indent=2)

# =============================================================== modes manifest
full_metrics = json.load(open(os.path.join(MOD, "metrics.json")))["results"]["MLP"]
manifest = {"modes": [
    {"id": "lengkap", "label": "Lengkap", "desc": "Akurasi terbaik, input penuh",
     "model": "assets/model/MLP.tflite", "contract": "assets/model/preprocessing.json",
     "fixtures": "assets/model/golden_fixtures.json",
     "f1": round(full_metrics["f1"], 3), "n_features": len(full_order)},
    {"id": "cepat", "label": "Cepat", "desc": "Input lebih sedikit, akurasi lebih rendah",
     "model": "assets/model/MLP_fast.tflite", "contract": "assets/model/preprocessing_fast.json",
     "fixtures": "assets/model/golden_fixtures_fast.json",
     "f1": round(metrics["f1"], 3), "n_features": len(selected)},
]}
json.dump(manifest, open(os.path.join(MOD, "modes.json"), "w"), indent=2)

# =============================================================== copy to app
os.makedirs(APP_ASSETS, exist_ok=True)
for fn in ["MLP_fast.tflite", "preprocessing_fast.json", "golden_fixtures_fast.json", "modes.json"]:
    shutil.copy(os.path.join(MOD, fn), os.path.join(APP_ASSETS, fn))
print(f"[COPY ] artefak mode cepat -> {APP_ASSETS}")

banner("TRADE-OFF")
print(f"{'':12}{'Lengkap(56)':>14}{'Cepat('+str(len(selected))+')':>14}")
for k in ["f1", "auc", "mcc", "precision", "recall"]:
    print(f"{k:12}{full_metrics[k]:>14.4f}{metrics[k]:>14.4f}")
print("DONE")
