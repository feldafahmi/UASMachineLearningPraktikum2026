"""
Bundle the ML results the app's "Model / Performa" tab needs into one small
asset: MLP vs TabNet-Inspired metrics, class balance, deployment modes, and the
top feature importances. Reads existing pipeline outputs (no retraining).

Run:  python src/export_app_performance.py
"""
import os, json, csv, shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOD = os.path.join(ROOT, "outputs", "models")
APP = os.path.join(ROOT, "flutter_app", "assets", "model")

metrics = json.load(open(os.path.join(MOD, "metrics.json")))
modes = json.load(open(os.path.join(MOD, "modes.json")))
contract = json.load(open(os.path.join(MOD, "preprocessing.json")))

KEYS = ["accuracy", "precision", "recall", "f1", "auc", "mcc"]
models = {
    name: {k: round(float(metrics["results"][name][k]), 4) for k in KEYS}
    for name in metrics["results"]
}

feats = []
with open(os.path.join(MOD, "feature_importance.csv")) as f:
    for row in csv.DictReader(f):
        feats.append({"name": row["feature"], "score": round(float(row["score"]), 4)})
feats = sorted(feats, key=lambda x: -x["score"])[:10]

dataset = {
    "source": "Telematik asuransi sintetis (So et al., 2021); konteks metodologi "
              "TabNet (McDonnell et al., 2023).",
    "rows": metrics.get("class_balance", {}).get("total", 0),
    "n_features": len(contract["feature_order"]),
    "n_numeric": len(contract["numeric_features"]),
    "n_onehot": len(contract["categorical_onehot"]),
    "categorical_cols": list(contract["categorical_values"].keys()),
    "target": "ClaimYN = 1 jika NB_Claim ≥ 1 (pengemudi pernah mengajukan klaim).",
    "leakage_dropped": ["NB_Claim", "AMT_Claim"],
    "split": "70% latih · 15% validasi · 15% test (stratified)",
    "steps": [
        "Data quality: cek missing/duplikat, clip Car.age negatif → 0.",
        "Encoding one-hot untuk kolom kategorikal.",
        "StandardScaler di-fit hanya pada data latih (tanpa leakage).",
        "SMOTE hanya pada data latih; validasi & test tetap distribusi asli.",
        "Outlier telematik IQR dilaporkan tapi dipertahankan (sinyal risiko).",
    ],
}

perf = {
    "models": models,
    "display_names": metrics.get("display_names", {}),
    "best": metrics.get("best_model", "MLP"),
    "class_balance": metrics.get("class_balance", {}),
    "metric_keys": KEYS,
    "modes": modes["modes"],
    "top_features": feats,
    "dataset": dataset,
}

os.makedirs(APP, exist_ok=True)
out = os.path.join(APP, "performance.json")
json.dump(perf, open(out, "w"), indent=2)
shutil.copy(out, os.path.join(MOD, "performance.json"))
print(f"[OK] wrote performance.json  models={list(models)}  "
      f"features={len(feats)}  modes={[m['id'] for m in modes['modes']]}")
