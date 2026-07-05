"""
============================================================================
 PIPELINE LENGKAP - Klasifikasi Risiko Klaim Pengemudi (Telematics Asuransi)
 UAS Praktikum Machine Learning 2026 - Jalur: Klasifikasi + Mobile
----------------------------------------------------------------------------
 Alur (mengikuti diagram soal, dilengkapi best practice):
   Input -> Data Quality Check -> Preprocessing -> Transformation ->
   Data Splitting -> Imbalance Handling (SMOTE) ->
   Deep Learning 1 (MLP) & Deep Learning 2 (TabNet-Inspired) ->
   Evaluasi & Komparasi -> Output (ekspor .keras/.tflite untuk Flutter)

 Target : ClaimYN = 1 jika NB_Claim >= 1 (pengemudi pernah mengajukan klaim).
 Kolom bocor (NB_Claim, AMT_Claim) DIBUANG agar tidak terjadi data leakage.

 Jalankan:  python3 src/train_eval.py          (full)
            SMOKE=1 python3 src/train_eval.py   (cepat, untuk uji pipeline)
============================================================================
"""
import os, json, sys, numpy as np, pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import seaborn as sns
import tensorflow as tf
from tensorflow.keras.callbacks import EarlyStopping
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import (accuracy_score, precision_score, recall_score,
                             f1_score, roc_auc_score, matthews_corrcoef,
                             confusion_matrix, roc_curve, precision_recall_curve,
                             classification_report)
from imblearn.over_sampling import SMOTE

sys.path.append(os.path.dirname(__file__))
from models import build_mlp, build_tabnet

# ---- reproducibility ----
SMOKE = os.environ.get("SMOKE") == "1"
SEED = 42
os.environ["PYTHONHASHSEED"] = str(SEED)
np.random.seed(SEED); tf.random.set_seed(SEED)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "data", "telematics.csv")
FIG  = os.path.join(ROOT, "outputs", "figures")
MOD  = os.path.join(ROOT, "outputs", "models")
os.makedirs(FIG, exist_ok=True); os.makedirs(MOD, exist_ok=True)

sns.set_style("whitegrid")
# label tampilan jujur: metode 2 adalah TabNet-Inspired, bukan TabNet penuh
DISPLAY = {"MLP": "MLP", "TabNet": "TabNet-Inspired"}
PALETTE = {"MLP": "#2563eb", "TabNet": "#16a34a"}

def banner(t): print("\n" + "=" * 68 + f"\n {t}\n" + "=" * 68)


# =========================================================== 1. INPUT (LOAD)
banner("1. INPUT - memuat data mentah")
df = pd.read_csv(DATA)
if SMOKE:
    df = df.sample(6000, random_state=SEED).reset_index(drop=True)
print(f"[LOAD] shape awal: {df.shape[0]} baris x {df.shape[1]} kolom")

# definisi target + kolom bocor
df["ClaimYN"] = (df["NB_Claim"] >= 1).astype(int)
TARGET = "ClaimYN"
LEAK   = ["NB_Claim", "AMT_Claim"]     # WAJIB dibuang: mendefinisikan target -> leakage
print(f"[TARGET] ClaimYN: positif={int(df[TARGET].sum())} "
      f"({100*df[TARGET].mean():.2f}%)  -> dataset IMBALANCED")
print(f"[LEAKAGE] kolom dibuang: {LEAK}")


# =========================================================== 2. DATA QUALITY CHECK
# (defensive - tetap dijalankan meski data sudah bersih)
banner("2. DATA QUALITY CHECK (defensive)")

# 2a. Missing values
na = df.isna().sum()
na = na[na > 0]
print(f"[NaN] total nilai hilang: {int(df.isna().sum().sum())}")
if len(na):
    print("      kolom bermasalah:\n", na)
    # imputasi median untuk numerik, modus untuk kategorikal
    for c in df.columns:
        if df[c].isna().any():
            if df[c].dtype.kind in "biufc":
                df[c] = df[c].fillna(df[c].median())
            else:
                df[c] = df[c].fillna(df[c].mode().iloc[0])
    print("      -> diimputasi (median numerik / modus kategorikal)")
else:
    print("      -> tidak ada yang perlu diimputasi")

# 2b. Duplicate rows
dup = int(df.duplicated().sum())
print(f"[DUPLICATE] baris duplikat: {dup}")
if dup:
    df = df.drop_duplicates().reset_index(drop=True)
    print(f"      -> dibuang, sisa {len(df)} baris")

# 2c. Sentinel / nilai tak valid: Car.age negatif itu mustahil -> clip ke 0
neg_carage = int((df["Car.age"] < 0).sum())
print(f"[SENTINEL] Car.age negatif (tidak valid): {neg_carage}")
if neg_carage:
    df["Car.age"] = df["Car.age"].clip(lower=0)
    print("      -> di-clip ke 0 (umur mobil tidak mungkin negatif)")

# tetapkan kolom setelah cleaning
cat_cols = ["Insured.sex", "Marital", "Car.use", "Region"]
num_cols = [c for c in df.columns if c not in cat_cols + LEAK + [TARGET]]

# 2d. Deteksi outlier IQR (LAPORKAN saja, tidak dibuang)
#     Alasan: pada telematics, nilai ekstrem (harsh braking, miles tinggi) adalah
#     SINYAL prediktif, bukan noise. Membuangnya justru menghapus perilaku berisiko.
banner("Deteksi Outlier (metode IQR) - dilaporkan, dipertahankan")
outlier_rep = {}
for c in num_cols:
    q1, q3 = df[c].quantile(0.25), df[c].quantile(0.75)
    iqr = q3 - q1
    lo, hi = q1 - 1.5 * iqr, q3 + 1.5 * iqr
    n_out = int(((df[c] < lo) | (df[c] > hi)).sum())
    if n_out:
        outlier_rep[c] = n_out
top_out = sorted(outlier_rep.items(), key=lambda kv: -kv[1])[:8]
print("[OUTLIER] 8 kolom dgn outlier terbanyak (IQR):")
for c, n in top_out:
    print(f"      {c:22s}: {n:>6d} ({100*n/len(df):.1f}%)")
print("      Keputusan: DIPERTAHANKAN (ekstrem telematics = sinyal risiko, "
      "bukan error). Robustness diserahkan ke StandardScaler + regularisasi model.")


# =========================================================== 3. PREPROCESSING (ENCODE)
banner("3. PREPROCESSING - encoding kategorikal (one-hot)")
df_enc = pd.get_dummies(df[cat_cols], prefix=cat_cols)
cat_feat = df_enc.columns.tolist()
X_all = pd.concat([df[num_cols], df_enc], axis=1).astype("float32")
y_all = df[TARGET].values
feature_names = X_all.columns.tolist()
print(f"[ENCODE] {len(cat_cols)} kolom kategorikal -> {len(cat_feat)} kolom one-hot")
print(f"[FEATURES] total fitur: {X_all.shape[1]} (numerik {len(num_cols)} + one-hot {len(cat_feat)})")

# diagnostik korelasi tinggi (dilaporkan; fitur tidak dibuang)
corr = X_all[num_cols].corr().abs()
pairs = (corr.where(np.triu(np.ones(corr.shape), 1).astype(bool))
             .stack().sort_values(ascending=False))
high = pairs[pairs > 0.9]
print(f"[KORELASI] pasangan fitur |r|>0.9: {len(high)} "
      f"(mis. {high.index[0][0]} vs {high.index[0][1]} = {high.iloc[0]:.2f})"
      if len(high) else "[KORELASI] tidak ada pasangan |r|>0.9")


# =========================================================== 4. DATA SPLITTING (stratified 70/15/15)
banner("4. DATA SPLITTING - stratified 70% / 15% / 15%")
X_tr, X_tmp, y_tr, y_tmp = train_test_split(
    X_all, y_all, test_size=0.30, stratify=y_all, random_state=SEED)
X_va, X_te, y_va, y_te = train_test_split(
    X_tmp, y_tmp, test_size=0.50, stratify=y_tmp, random_state=SEED)
print(f"[SPLIT] train={len(X_tr)}  val={len(X_va)}  test={len(X_te)}")
print(f"        positif -> train={int(y_tr.sum())} val={int(y_va.sum())} test={int(y_te.sum())}")


# =========================================================== 5. TRANSFORMATION (scaling, fit di train)
banner("5. TRANSFORMATION - StandardScaler (fit HANYA di train)")
scaler = StandardScaler().fit(X_tr[num_cols])
def scale(Xdf):
    X = Xdf.copy()
    X[num_cols] = scaler.transform(X[num_cols])
    return X.values.astype("float32")
Xtr, Xva, Xte = scale(X_tr), scale(X_va), scale(X_te)
print("[SCALE] mean/scale disimpan untuk inferensi Flutter (preprocessing.json)")


# =========================================================== 6. IMBALANCE HANDLING (SMOTE, train-only)
banner("6. IMBALANCE HANDLING - SMOTE (hanya pada data TRAIN)")
sm = SMOTE(random_state=SEED)
Xtr_res, ytr_res = sm.fit_resample(Xtr, y_tr)
print(f"[SMOTE] train {len(Xtr)} -> {len(Xtr_res)} (seimbang: "
      f"{int((ytr_res==0).sum())} neg / {int((ytr_res==1).sum())} pos)")
print("        val & test TIDAK di-resample (evaluasi tetap pada distribusi asli)")


# =========================================================== 7. DEEP LEARNING 1 & 2
banner("7. MODELING - Deep Learning 1 (MLP) & 2 (TabNet-Inspired)")
EPOCHS = 3 if SMOKE else 60
BATCH  = 512
INPUT_DIM = Xtr_res.shape[1]

def train_model(builder, name):
    tf.keras.backend.clear_session()
    tf.random.set_seed(SEED)
    model = builder(INPUT_DIM)
    model.compile(optimizer=tf.keras.optimizers.Adam(1e-3),
                  loss="binary_crossentropy",
                  metrics=["accuracy", tf.keras.metrics.AUC(name="auc")])
    es = EarlyStopping(monitor="val_auc", mode="max", patience=8,
                       restore_best_weights=True, verbose=0)
    hist = model.fit(Xtr_res, ytr_res, validation_data=(Xva, y_va),
                     epochs=EPOCHS, batch_size=BATCH, callbacks=[es], verbose=0)
    print(f"[TRAIN] {DISPLAY[name]:16s}: {len(hist.history['loss'])} epoch, "
          f"best val_auc={max(hist.history['val_auc']):.4f}")
    return model, hist.history

def best_threshold(model):
    # ambang optimal dicari di VALIDATION (bukan test) -> maksimalkan F1
    p = model.predict(Xva, verbose=0).ravel()
    prec, rec, thr = precision_recall_curve(y_va, p)
    f1 = 2 * prec * rec / (prec + rec + 1e-9)
    return float(thr[np.argmax(f1[:-1])])

def evaluate(model, thr):
    p = model.predict(Xte, verbose=0).ravel()
    yp = (p >= thr).astype(int)
    m = dict(accuracy=accuracy_score(y_te, yp),
             precision=precision_score(y_te, yp, zero_division=0),
             recall=recall_score(y_te, yp, zero_division=0),
             f1=f1_score(y_te, yp, zero_division=0),
             auc=roc_auc_score(y_te, p),
             mcc=matthews_corrcoef(y_te, yp),
             threshold=thr)
    return m, p, yp

results, histories, probs, preds, models = {}, {}, {}, {}, {}
for builder, name in [(build_mlp, "MLP"), (build_tabnet, "TabNet")]:
    model, hist = train_model(builder, name)
    thr = best_threshold(model)
    met, p, yp = evaluate(model, thr)
    results[name], histories[name] = met, hist
    probs[name], preds[name], models[name] = p, yp, model
    model.save(os.path.join(MOD, f"{name}.keras"))
    print(f"[EVAL ] {DISPLAY[name]:16s}: F1={met['f1']:.3f} Recall={met['recall']:.3f} "
          f"Prec={met['precision']:.3f} AUC={met['auc']:.3f} MCC={met['mcc']:.3f} thr={thr:.3f}")


# =========================================================== 8. EVALUASI & KOMPARASI (figures)
banner("8. EVALUASI & KOMPARASI - membuat semua grafik")

# (a) kurva training: accuracy + loss per model
for name, h in histories.items():
    fig, ax = plt.subplots(1, 2, figsize=(11, 4))
    ax[0].plot(h["accuracy"], label="Train", color=PALETTE[name])
    ax[0].plot(h["val_accuracy"], label="Validation", color="#f59e0b")
    ax[0].set_title(f"Model Accuracy - {DISPLAY[name]}")
    ax[0].set_xlabel("Epoch"); ax[0].set_ylabel("Accuracy"); ax[0].legend()
    ax[1].plot(h["loss"], label="Train Loss", color=PALETTE[name])
    ax[1].plot(h["val_loss"], label="Validation Loss", color="#f59e0b")
    ax[1].set_title(f"Model Loss - {DISPLAY[name]}")
    ax[1].set_xlabel("Epoch"); ax[1].set_ylabel("Loss"); ax[1].legend()
    plt.tight_layout(); plt.savefig(os.path.join(FIG, f"training_{name}.png"), dpi=140); plt.close()

# (b) confusion matrix per model
for name in results:
    cm = confusion_matrix(y_te, preds[name])
    fig, ax = plt.subplots(figsize=(4.6, 4))
    sns.heatmap(cm, annot=True, fmt="d", cmap="Blues", cbar=False,
                xticklabels=["Tdk Berisiko", "Berisiko"],
                yticklabels=["Tdk Berisiko", "Berisiko"], ax=ax)
    ax.set_title(f"Confusion Matrix - {DISPLAY[name]}")
    ax.set_xlabel("Prediksi"); ax.set_ylabel("Aktual")
    plt.tight_layout(); plt.savefig(os.path.join(FIG, f"confusion_{name}.png"), dpi=140); plt.close()

# (c) ROC
fig, ax = plt.subplots(figsize=(5.5, 5))
for name in results:
    fpr, tpr, _ = roc_curve(y_te, probs[name])
    ax.plot(fpr, tpr, color=PALETTE[name], label=f"{DISPLAY[name]} (AUC={results[name]['auc']:.3f})")
ax.plot([0, 1], [0, 1], "--", color="grey", label="Chance")
ax.set_xlabel("False Positive Rate"); ax.set_ylabel("True Positive Rate")
ax.set_title("ROC Curve - MLP vs TabNet-Inspired"); ax.legend()
plt.tight_layout(); plt.savefig(os.path.join(FIG, "roc_comparison.png"), dpi=140); plt.close()

# (d) Precision-Recall
fig, ax = plt.subplots(figsize=(5.5, 5))
for name in results:
    prec, rec, _ = precision_recall_curve(y_te, probs[name])
    ax.plot(rec, prec, color=PALETTE[name], label=DISPLAY[name])
ax.axhline(y_te.mean(), ls="--", color="grey", label=f"Baseline ({y_te.mean():.3f})")
ax.set_xlabel("Recall"); ax.set_ylabel("Precision")
ax.set_title("Precision-Recall Curve"); ax.legend()
plt.tight_layout(); plt.savefig(os.path.join(FIG, "pr_comparison.png"), dpi=140); plt.close()

# (e) bar komparasi metrik
morder = ["accuracy", "precision", "recall", "f1", "auc", "mcc"]
fig, ax = plt.subplots(figsize=(8, 4.5))
x = np.arange(len(morder)); w = 0.38
for i, name in enumerate(results):
    vals = [results[name][k] for k in morder]
    b = ax.bar(x + (i - 0.5) * w, vals, w, label=DISPLAY[name], color=PALETTE[name])
    ax.bar_label(b, fmt="%.2f", fontsize=8, padding=2)
ax.set_xticks(x); ax.set_xticklabels([m.upper() for m in morder])
ax.set_ylim(0, 1.05); ax.set_title("Perbandingan Metrik - MLP vs TabNet-Inspired"); ax.legend()
plt.tight_layout(); plt.savefig(os.path.join(FIG, "metrics_comparison.png"), dpi=140); plt.close()

# (f) distribusi target (EDA)
fig, ax = plt.subplots(figsize=(5, 4))
vc = pd.Series(y_all).value_counts().sort_index()
b = ax.bar(["Tidak Berisiko (0)", "Berisiko (1)"], vc.values, color=["#94a3b8", "#dc2626"])
ax.bar_label(b, fmt="%d"); ax.set_title("Distribusi Kelas Target (Imbalanced)")
ax.set_ylabel("Jumlah Sampel")
plt.tight_layout(); plt.savefig(os.path.join(FIG, "target_distribution.png"), dpi=140); plt.close()

# (g) boxplot deteksi outlier (bukti tahap preprocessing)
box_cols = [c for c, _ in top_out[:6]] if top_out else num_cols[:6]
fig, ax = plt.subplots(figsize=(9, 4.5))
df[box_cols].boxplot(ax=ax, rot=20)
ax.set_title("Deteksi Outlier (IQR) - 6 fitur telematics teratas")
ax.set_ylabel("Nilai (skala asli)")
plt.tight_layout(); plt.savefig(os.path.join(FIG, "outlier_boxplot.png"), dpi=140); plt.close()


# =========================================================== 9. OUTPUT (artefak + TFLite)
banner("9. OUTPUT - simpan metrik, model, dan ekspor TFLite untuk Flutter")
best = max(results, key=lambda k: results[k]["f1"])

with open(os.path.join(MOD, "metrics.json"), "w") as f:
    json.dump({"results": results,
               "display_names": DISPLAY,
               "best_model": best,
               "class_balance": {"positive": int(y_all.sum()),
                                 "total": int(len(y_all)),
                                 "pct": float(y_all.mean())},
               "n_features": INPUT_DIM,
               "imbalance_method": "SMOTE (train-only)",
               "outlier_report_top": dict(top_out),
               "split": {"train": len(Xtr), "val": len(Xva), "test": len(Xte)}},
              f, indent=2)

prep = {
    "feature_order": feature_names,
    "numeric_features": num_cols,
    "categorical_onehot": cat_feat,
    "scaler_mean": dict(zip(num_cols, scaler.mean_.tolist())),
    "scaler_scale": dict(zip(num_cols, scaler.scale_.tolist())),
    "categorical_values": {c: sorted(df[c].unique().tolist()) for c in cat_cols},
    "cleaning_rules": {"Car.age": "clip negatif ke 0"},
    "best_model": best,
    "thresholds": {k: results[k]["threshold"] for k in results},
}
with open(os.path.join(MOD, "preprocessing.json"), "w") as f:
    json.dump(prep, f, indent=2)

for name, model in models.items():
    conv = tf.lite.TFLiteConverter.from_keras_model(model)
    conv.optimizations = [tf.lite.Optimize.DEFAULT]
    tfl = conv.convert()
    with open(os.path.join(MOD, f"{name}.tflite"), "wb") as f:
        f.write(tfl)
    print(f"[TFLITE] {name}.tflite = {len(tfl)/1024:.1f} KB")

# sample prediksi (untuk bagian 'hasil prediksi' di laporan)
sample = pd.DataFrame({
    "aktual": y_te[:15],
    "prob_MLP": probs["MLP"][:15].round(3),
    "pred_MLP": preds["MLP"][:15],
    "prob_TabNet_Inspired": probs["TabNet"][:15].round(3),
    "pred_TabNet_Inspired": preds["TabNet"][:15],
})
sample.to_csv(os.path.join(MOD, "sample_predictions.csv"), index=False)

# classification report teks (untuk laporan)
with open(os.path.join(MOD, "classification_reports.txt"), "w") as f:
    for name in results:
        f.write(f"=== {DISPLAY[name]} ===\n")
        f.write(classification_report(y_te, preds[name],
                target_names=["Tdk Berisiko", "Berisiko"], zero_division=0))
        f.write("\n")

banner("RINGKASAN KOMPARASI")
print(f"{'Metric':<12}{'MLP':>12}{'TabNet-Insp':>14}")
for k in morder:
    print(f"{k:<12}{results['MLP'][k]:>12.4f}{results['TabNet'][k]:>14.4f}")
print(f"\nMODEL TERBAIK (F1) -> {DISPLAY[best]} (di-deploy ke Flutter)")
print("DONE")
