# Digest Implementasi Mobile — Driver Risk App (Flutter)

> Ringkasan padat untuk menulis bagian "Implementasi Mobile" laporan.
> App: `flutter_app/` (package `driver_risk_app`), ~3.300 baris Dart, 24 file.

## 1. Tujuan
Aplikasi Flutter untuk **klasifikasi risiko klaim pengemudi**. Men-deploy model
terbaik (MLP) hasil pipeline ML ke perangkat: input fitur pengemudi → prediksi
probabilitas risiko → label "Berisiko / Tidak Berisiko" (threshold 0.844).

## 2. Tech stack
- **Flutter/Dart** (SDK ^3.10.8), Material 3, tema light/dark ikut sistem.
- **tflite_flutter 0.12** — inferensi TensorFlow Lite **on-device / offline**.
- **file_picker 8.1** — impor telematics (JSON/CSV).
- **http 1.2** — mode Cloud (POST ke backend Flask), alternatif on-device.
- Tanpa dependency state-management eksternal; state via `StatefulWidget`.

## 3. Arsitektur (alur prediksi)
```
Form input (fitur mentah)
 └─ Preprocessor.buildVector()  clip Car.age → susun feature_order → scale numeric / one-hot
     └─ RiskClassifier.predict()  TFLite Interpreter (singleton) → sigmoid prob
         └─ RiskResult  prob ≥ threshold → Berisiko / Tidak Berisiko
```
Layer & lokasi file:
| Layer | File |
|---|---|
| Kontrak deployment (`preprocessing.json`) | `lib/ml/preprocessing_contract.dart` |
| Preprocessing (mirror `src/train_eval.py`, pure Dart) | `lib/ml/preprocessor.dart` |
| Lifecycle model (load sekali, reuse, dispose) | `lib/ml/risk_classifier.dart` |
| Skorer Cloud (POST ke Flask) | `lib/data/remote_classifier.dart` |
| Model data (input/hasil/performa) | `lib/models/` |
| UI (form + hasil + tab) | `lib/ui/` |
| Aset (model + kontrak + fixtures) | `assets/model/` |

## 4. Struktur UI — 3 tab (`root_scaffold.dart`, `IndexedStack` menjaga state)
1. **Prediksi** (`home_screen.dart`, 588 baris) — form input fitur; toggle mode
   "Lengkap" (56 fitur) vs "Cepat" (28 fitur); controller dibangun atas *union*
   kedua mode agar nilai tetap saat ganti mode; dukung preset & impor telematics;
   hasil tampil di bottom-sheet (`result_sheet.dart`) + gauge (`risk_gauge.dart`).
2. **Model / Performa** (`model_screen.dart`) — perbandingan MLP vs TabNet-Inspired,
   metrik (akurasi/presisi/recall/F1/AUC/MCC), mode deployment, top feature
   importance, catatan metodologi. Read-only dari `performance.json`.
3. **Dataset** (`dataset_screen.dart`) — sumber data, definisi target, komposisi
   fitur, split train/test, langkah preprocessing. Read-only dari `performance.json`.

## 5. Integrasi ML (poin kunci laporan)
- **On-device inference**: `Interpreter.fromAsset` (2 thread), tensor input `[1,56]`
  float32 → output `[1,1]` sigmoid. Model & kontrak dimuat sekali (singleton) lalu
  dipakai ulang tiap prediksi, di-`dispose` di akhir.
- **Preprocessor pure Dart** mereplikasi pipeline Python langkah-demi-langkah:
  (1) cleaning `Car.age` negatif→0, (2) susun sesuai `feature_order`, (3) scale
  numerik `(x-mean)/scale`, (4) one-hot kolom `Col_Value` (tak di-scale).
- **Contract-driven / manifest-driven**: menambah mode atau retraining model
  = swap 2 aset (`.tflite` + `preprocessing.json`) via `modes.json`, **tanpa ubah Dart**.
- **Dua mode deployment**: on-device (offline, default) & Cloud (`remote_classifier.dart`
  POST `/api/predict` ke Flask) — hasil identik karena preprocessing+model sama.
- **Impor telematics** (`telematics_import.dart`): parser JSON & CSV (format
  `feature,value` per baris atau header+baris nilai), pure Dart & teruji.

## 6. Jaminan korektnes (nilai plus untuk laporan)
- `test/golden_preprocessor_test.dart`: memastikan preprocessor Dart mereproduksi
  vektor ter-scale Python dalam toleransi **1e-4** untuk baris uji nyata.
- Fixtures diregenerasi `python src/make_golden_fixture.py` tiap retraining.
- Screen Model/Dataset read-only dari JSON → angka selalu jujur & unit-testable.

## 7. Cara jalan
```bash
flutter pub get
flutter test    # golden test (tanpa device)
flutter run     # butuh device/emulator Android untuk TFLite
```
