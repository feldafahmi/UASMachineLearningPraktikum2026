## 3.10 Implementasi Mobile

Tahap implementasi mobile bertujuan mengoperasionalkan model klasifikasi risiko
klaim pengemudi terbaik (MLP) ke dalam sebuah aplikasi yang dapat digunakan
pengguna akhir. Aplikasi dikembangkan menggunakan framework *Flutter* dengan
bahasa *Dart*, sehingga dari satu basis kode dapat dihasilkan aplikasi lintas
platform (Android/iOS). Aplikasi diberi nama *Driver Risk App* dan dirancang
mampu melakukan inferensi **secara luring (on-device)** menggunakan
*TensorFlow Lite*, sehingga prediksi tetap dapat dilakukan tanpa koneksi
internet.

### 3.10.1 Arsitektur Aplikasi

Aplikasi disusun dengan pemisahan tanggung jawab (*separation of concerns*)
menjadi beberapa lapisan agar mudah diuji dan dipelihara. Alur prediksi
berjalan sebagai berikut:

1. Pengguna memasukkan nilai fitur pengemudi melalui formulir (*input layer*).
2. `Preprocessor` mengubah data mentah menjadi vektor fitur bernilai numerik
   sesuai kontrak model.
3. `RiskClassifier` menjalankan inferensi pada model TFLite dan menghasilkan
   probabilitas risiko.
4. Hasil (`RiskResult`) diklasifikasikan menjadi label "Berisiko" atau
   "Tidak Berisiko" berdasarkan nilai ambang (*threshold*).

Pembagian lapisan dan berkasnya ditunjukkan pada Tabel 3.x.

| Lapisan | Tanggung Jawab | Berkas |
|---|---|---|
| Kontrak deployment | Definisi urutan fitur, parameter *scaler*, dan *threshold* | `lib/ml/preprocessing_contract.dart` |
| Prapemrosesan | Replikasi pipeline Python secara *pure Dart* | `lib/ml/preprocessor.dart` |
| Model / inferensi | Pemuatan dan siklus hidup model TFLite | `lib/ml/risk_classifier.dart` |
| Inferensi awan | Alternatif skoring via API backend | `lib/data/remote_classifier.dart` |
| Model data | Representasi input, hasil, dan performa | `lib/models/` |
| Antarmuka | Formulir input, hasil, dan tab informasi | `lib/ui/` |
| Aset | Berkas model, kontrak, dan *fixtures* | `assets/model/` |

### 3.10.2 Teknologi dan Pustaka

Pengembangan memanfaatkan sejumlah pustaka utama:

- **`tflite_flutter`** — menjalankan inferensi model TensorFlow Lite secara
  langsung pada perangkat (luring).
- **`file_picker`** — memungkinkan impor data telematika dari berkas JSON/CSV.
- **`http`** — mendukung mode Awan (*Cloud*) dengan mengirim permintaan ke
  backend *Flask*.

Antarmuka menggunakan *Material Design 3* dengan dukungan tema terang dan gelap
mengikuti pengaturan sistem.

### 3.10.3 Prapemrosesan pada Perangkat

Agar prediksi konsisten dengan proses pelatihan, langkah prapemrosesan pada
aplikasi direplikasi secara identik dengan pipeline Python (`src/train_eval.py`).
Kelas `Preprocessor` mengubah masukan mentah menjadi vektor fitur melalui empat
tahap berurutan:

1. **Pembersihan** — nilai `Car.age` yang negatif dijadikan 0.
2. **Penyusunan** — fitur ditata mengikuti urutan `feature_order` pada kontrak.
3. **Penskalaan** — fitur numerik distandarisasi dengan rumus `(x − mean) / scale`.
4. **One-hot encoding** — fitur kategorikal dikodekan menjadi kolom biner tanpa
   penskalaan.

Modul ini ditulis sebagai *pure Dart* (tanpa ketergantungan Flutter) agar dapat
diuji secara unit.

### 3.10.4 Pemuatan dan Inferensi Model

Kelas `RiskClassifier` bertanggung jawab atas siklus hidup model. Model dan
kontraknya dimuat **satu kali** saat aplikasi mulai (pola *singleton*), lalu
digunakan kembali untuk setiap prediksi guna menghemat sumber daya, dan
dilepaskan (*dispose*) ketika tidak lagi diperlukan. Inferensi menerima tensor
masukan berdimensi `[1, 56]` bertipe *float32* dan menghasilkan keluaran
`[1, 1]` berupa nilai probabilitas hasil fungsi *sigmoid*. Nilai tersebut
kemudian dibandingkan dengan *threshold* (0,844) untuk menentukan label akhir.

Desain ini bersifat *contract-driven*: pembaruan model (retraining) atau
penambahan varian cukup dilakukan dengan mengganti dua berkas aset
(`.tflite` dan `preprocessing.json`) melalui berkas manifes `modes.json`,
**tanpa mengubah kode Dart**.

### 3.10.5 Mode Deployment

Aplikasi menyediakan dua mode inferensi yang menghasilkan keluaran identik:

1. **Mode Luring (On-device)** — prediksi dijalankan langsung pada perangkat
   menggunakan TFLite; menjadi mode utama karena tidak memerlukan koneksi.
2. **Mode Awan (Cloud)** — data fitur dikirim ke backend *Flask* melalui
   `RemoteClassifier` (permintaan POST ke `/api/predict`) yang menjalankan
   prapemrosesan dan model yang sama di sisi server.

Selain itu, disediakan pula dua **varian model**, yaitu mode "Lengkap"
(56 fitur) dan mode "Cepat" (28 fitur), yang dapat dipilih pengguna sesuai
kebutuhan akurasi dan kecepatan.

### 3.10.6 Rancangan Antarmuka

Antarmuka aplikasi terdiri atas tiga tab yang dikelola oleh `RootScaffold`
menggunakan `IndexedStack` sehingga status tiap tab tetap terjaga saat
berpindah:

1. **Tab Prediksi** — formulir input fitur pengemudi. Pengguna dapat mengganti
   varian model, mengisi data secara manual, menggunakan *preset*, atau
   mengimpor data telematika. Hasil prediksi ditampilkan dalam *bottom-sheet*
   yang dilengkapi *gauge* visual tingkat risiko.
2. **Tab Model / Performa** — menampilkan perbandingan model, metrik evaluasi
   (akurasi, presisi, *recall*, F1, AUC, MCC), mode deployment, serta
   kepentingan fitur teratas.
3. **Tab Dataset** — menyajikan konteks data pelatihan: sumber, definisi target,
   komposisi fitur, pembagian data, dan langkah prapemrosesan.

Tab Model dan Dataset bersifat *read-only* dan sepenuhnya digerakkan oleh berkas
`performance.json` sehingga angka yang ditampilkan selalu konsisten dengan hasil
eksperimen.

### 3.10.7 Impor Data Telematika

Untuk mempermudah pengisian, aplikasi menyediakan fitur impor data telematika
melalui kelas `TelematicsImport`. Fitur ini mendukung format JSON (objek
`{fitur: nilai}`) maupun CSV (baik pasangan `fitur,nilai` per baris maupun satu
baris tajuk diikuti satu baris nilai). Modul ini juga ditulis *pure Dart* agar
dapat diuji secara terpisah.

### 3.10.8 Pengujian dan Jaminan Korektnes

Untuk menjamin bahwa hasil prediksi pada aplikasi identik dengan hasil pipeline
Python, dilakukan **pengujian golden** (`test/golden_preprocessor_test.dart`).
Pengujian ini memverifikasi bahwa vektor fitur yang dihasilkan `Preprocessor`
Dart mereproduksi vektor hasil Python dalam toleransi galat 1×10⁻⁴ untuk baris
data uji nyata. Berkas *fixtures* diregenerasi setiap kali model dilatih ulang.
Pengujian ini dapat dijalankan tanpa perangkat fisik, sehingga korektnes
prapemrosesan dapat diverifikasi secara otomatis dan berkelanjutan.
