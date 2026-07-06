# Klasifikasi Risiko Klaim Pengemudi — MLP vs TabNet-Inspired + Deployment Flutter

**UAS Praktikum Machine Learning 2026 — Kelompok 9**
Jalur: **Klasifikasi + Mobile**

Membandingkan **dua metode Deep Learning** (Deep MLP vs **TabNet-Inspired**) pada satu dataset
telematics asuransi untuk mengklasifikasikan pengemudi **berisiko** (pernah mengajukan klaim)
vs **tidak berisiko**, lalu men-deploy model terbaik ke aplikasi **Flutter** via TensorFlow Lite
(inferensi on-device).

Dataset & konteks metodologi: McDonnell et al. (2023), *Deep learning in insurance: Accuracy and
model interpretability using TabNet*, Expert Systems With Applications 217, 119543. Dataset
telematics sintetis dari So et al. (2021). Paper dipakai sebagai **konteks**, bukan replikasi ketat.

> **Catatan penamaan:** metode 2 disebut **TabNet-Inspired**, bukan TabNet penuh. Ia mempertahankan
> ide inti TabNet (multi-step sequential decision, attentive feature masking, GLU feature transformer)
> tetapi memakai **softmax** (bukan sparsemax) dan **BatchNorm standar** (bukan Ghost BatchNorm) agar
> 100% kompatibel dengan TensorFlow Lite untuk deployment mobile tanpa flex ops.

---

## Ringkasan Hasil

Dataset sangat **imbalanced** (hanya 4.27% pengemudi berisiko), sehingga **akurasi menyesatkan**
dan evaluasi difokuskan pada F1, Recall, AUC, dan MCC.

| Metrik    | MLP        | TabNet-Inspired |
|-----------|------------|-----------------|
| Accuracy  | **0.9331** | 0.9261          |
| Precision | **0.3180** | 0.2325          |
| Recall    | **0.4945** | 0.3167          |
| F1-Score  | **0.3871** | 0.2682          |
| AUC       | **0.8754** | 0.8303          |
| MCC       | **0.3631** | 0.2333          |

**Temuan utama:** MLP yang lebih sederhana **mengungguli** TabNet-Inspired pada metrik kunci
(F1, AUC, MCC). Konsisten dengan literatur (Grinsztajn et al. 2022; Shwartz-Ziv & Armon 2022)
bahwa arsitektur Deep Learning kompleks tidak selalu unggul pada data tabular.
**Model terbaik = MLP**, dan model inilah yang di-deploy ke aplikasi mobile.

Perhatikan kontras Accuracy ~0.94 vs F1 ~0.38: bukti kuat bahwa akurasi tinggi ≠ model bagus
pada data imbalanced.

---

## Pipeline (mengikuti diagram soal + best practice)

1. **Input** — memuat 100.000 baris telematics; definisi target `ClaimYN = (NB_Claim >= 1)`;
   buang kolom bocor `NB_Claim`, `AMT_Claim` (mencegah data leakage).
2. **Data Quality Check** (defensive) — cek missing value (+ imputasi median jika ada),
   cek & buang duplikat, **clip `Car.age` negatif → 0** (nilai sentinel tak valid),
   deteksi outlier IQR (dilaporkan, dipertahankan karena ekstrem telematics = sinyal risiko).
3. **Preprocessing** — one-hot encoding kolom kategorikal; diagnostik korelasi tinggi dilaporkan.
4. **Transformation** — StandardScaler (fit **hanya** di train, tanpa leakage).
5. **Data Splitting** — stratified 70% train / 15% validation / 15% test.
6. **Imbalance Handling** — **SMOTE** (hanya pada train); val & test tetap distribusi asli.
7. **Modeling** — dua metode DL paralel: MLP (128-64-32 + BatchNorm + Dropout) &
   TabNet-Inspired (multi-step + attentive mask softmax + GLU).
8. **Evaluasi & Komparasi** — threshold optimal dicari di validation (maks F1);
   dievaluasi di test (accuracy, precision, recall, F1, AUC, MCC), confusion matrix, ROC, PR.
9. **Output** — model terbaik diekspor ke `.tflite` untuk inferensi on-device Flutter.

> **Catatan:** PCA & feature engineering berat sengaja TIDAK dipakai — gain-nya tidak signifikan
> pada data ini dan mengubah kontrak fitur untuk Flutter. Kolinearitas ditangani via regularisasi model.

---

## Analisis Tambahan: Feature Selection

Untuk menguji apakah seleksi/ekstraksi fitur memberi manfaat (notebook 04), fitur diranking
dengan **Mutual Information** + **ANOVA F-test**, lalu MLP diuji pada beberapa jumlah fitur (K).

| K (jumlah fitur) | F1     | AUC    | MCC    |
|------------------|--------|--------|--------|
| 12               | 0.240  | 0.816  | 0.213  |
| 28               | 0.295  | 0.853  | 0.273  |
| **56 (semua)**   | **0.364** | **0.872** | **0.342** |

**Temuan:** performa **naik monoton** seiring bertambahnya fitur; menyeleksi subset justru
**menurunkan** F1 (0.364 -> 0.295 pada K=28). Penyebabnya rasio sampel:fitur sangat sehat
(100k : 56) sehingga tidak ada curse of dimensionality, dan NN sudah tahan fitur redundan lewat
L2 + dropout. **Ekstraksi fitur (PCA) juga tidak dipakai** karena pada ablation menurunkan F1
(0.293 -> 0.269) dan menghapus interpretability.

Fitur paling prediktif: `Total.miles.driven`, `Annual.pct.driven`, `Duration` - konsisten dengan
intuisi asuransi (exposure berkendara lebih besar = risiko klaim lebih tinggi). Jadi seleksi fitur
di sini bernilai untuk **interpretability**, bukan peningkatan akurasi. **Deployment tetap memakai
seluruh 56 fitur.**

---

## Struktur Proyek

```
UAS_Kelompok9/
├── data/
│   └── telematics.csv                # dataset asli (100.000 baris, 52 kolom)
├── notebooks/
│   ├── 01_EDA_Preprocessing.ipynb    # input, data quality, preprocessing, split, SMOTE
│   ├── 02_Training_Modeling.ipynb    # arsitektur & training MLP + TabNet-Inspired
│   ├── 03_Evaluasi_Komparasi.ipynb   # evaluasi, confusion matrix, ROC/PR, ekspor TFLite
│   └── 04_Feature_Selection.ipynb    # analisis tambahan: ranking fitur (MI+ANOVA) & sweep
├── src/
│   ├── models.py                     # arsitektur MLP & TabNet-Inspired (serializable, TFLite-ready)
│   ├── train_eval.py                 # pipeline lengkap sekali jalan (alternatif notebook)
│   ├── train_fast_model.py           # latih varian "Mode Cepat" (28 fitur) + manifes modes.json
│   ├── export_tflite_compat.py       # re-ekspor MLP.keras → MLP.tflite float32 (kompatibel device)
│   ├── make_golden_fixture.py        # golden fixtures untuk uji korektnes preprocessor Dart
│   ├── export_weights.py             # dump bobot NumPy untuk backend (tanpa TensorFlow)
│   └── export_app_performance.py     # hasilkan performance.json untuk tab Model/Dataset app
├── flutter_app/                      # aplikasi mobile Flutter (inferensi on-device TFLite)
│   ├── lib/                          # source Dart (ml, data, models, ui)
│   ├── test/                         # unit test (termasuk golden preprocessor test)
│   └── assets/model/                 # .tflite + kontrak JSON + fixtures (2 mode)
├── backend/                          # API Flask (Cloud mode; NumPy-only, tanpa TensorFlow)
│   ├── app.py                        # server & endpoint /api/predict
│   └── models/                       # bobot .npz + kontrak (dihasilkan export_weights.py)
├── outputs/
│   ├── figures/                      # semua grafik hasil
│   ├── processed/                    # data terproses (dihasilkan notebook 01)
│   └── models/                       # .keras, .tflite, metrics.json, preprocessing.json, modes.json
├── requirements.txt
└── README.md
```

---

## Cara Menjalankan

```bash
pip install -r requirements.txt

# Opsi A — jalankan notebook berurutan (menampilkan setiap tahap)
jupyter notebook   # jalankan 01 -> 02 -> 03

# Opsi B — pipeline sekali jalan (regenerasi semua grafik + model + tflite)
python src/train_eval.py

# Opsi C — smoke run cepat (sampel 6k baris, 3 epoch) untuk validasi pipeline end-to-end
SMOKE=1 python src/train_eval.py
```

> Catatan: `train_eval.py` melatih ulang dari awal, sehingga angkanya bisa berbeda tipis dari
> output notebook (variasi wajar training DL; SEED sudah di-set). Notebook adalah sumber acuan hasil.

### Regenerasi aset deployment (setelah retraining)

Jalankan berurutan agar aset mobile & backend sinkron dengan model terbaru:

```bash
python src/export_tflite_compat.py   # MLP.tflite float32 (kompatibel runtime device)
python src/make_golden_fixture.py    # golden_fixtures.json untuk uji preprocessor
python src/train_fast_model.py       # varian "Mode Cepat" + modes.json + copy ke flutter_app/assets
python src/export_weights.py         # bobot NumPy untuk backend Cloud
```

---

## Deployment Mobile (Flutter)

Model terbaik (MLP) diekspor ke `.tflite` dan di-*bundle* ke aplikasi Flutter di `flutter_app/`
untuk **inferensi on-device (luring)**. File `preprocessing.json` menjadi *kontrak deployment*:
urutan fitur, parameter scaler (mean/scale), mapping kategori, aturan cleaning, dan threshold
klasifikasi — semua yang dibutuhkan untuk mereplikasi preprocessing di sisi Flutter sebelum inferensi.

**Dua varian model** (dipilih saat runtime, dideklarasikan di `assets/model/modes.json`):

| Mode | Jumlah fitur | Keterangan |
|---|---|---|
| **Lengkap** | 56 | akurasi penuh (model utama) |
| **Cepat** | 28 | fitur terpilih (MI + ANOVA), input lebih ringkas |

**Dua mode inferensi** dengan keluaran identik:

- **On-device** — dijalankan langsung di perangkat via `tflite_flutter` (default, tanpa internet).
- **Cloud** — mengirim fitur ke backend Flask (`backend/`, NumPy-only) melalui `POST /api/predict`;
  hasil byte-compatible dengan on-device (diverifikasi terhadap golden fixtures).

**Jaminan korektnes:** `flutter_app/test/golden_preprocessor_test.dart` memastikan preprocessor
Dart mereproduksi vektor Python dalam toleransi 1×10⁻⁴.

```bash
# Aplikasi mobile
cd flutter_app && flutter pub get && flutter test   # uji (tanpa device)
flutter run                                          # butuh device/emulator Android

# Backend Cloud (opsional)
pip install -r backend/requirements.txt && python backend/app.py   # http://localhost:5000
```

Detail lebih lanjut: [`flutter_app/README.md`](flutter_app/README.md) dan [`backend/README.md`](backend/README.md).

---

Kelompok 01: 
1. Faisal Akbar / 187241107
2. Muhammad Felda Fahmi / 187241080
