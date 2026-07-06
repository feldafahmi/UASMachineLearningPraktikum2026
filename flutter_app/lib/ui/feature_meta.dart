import 'package:flutter/material.dart';

/// Human-facing metadata for the raw feature keys: friendly labels, units, and
/// how features are grouped into collapsible form sections. Kept declarative so
/// the form stays readable; any feature NOT covered here still renders via a
/// humanised fallback label and an "Lainnya" group (see [groupFeatures]).

const _labels = <String, String>{
  // Profil
  'Insured.sex': 'Jenis Kelamin',
  'Marital': 'Status Pernikahan',
  'Car.use': 'Penggunaan Mobil',
  'Region': 'Wilayah',
  'Insured.age': 'Usia Tertanggung',
  'Car.age': 'Usia Mobil',
  'Credit.score': 'Skor Kredit',
  'Years.noclaims': 'Tahun Tanpa Klaim',
  'Territory': 'Kode Teritori',
  'Duration': 'Durasi Polis',
  // Eksposur
  'Annual.miles.drive': 'Estimasi Jarak Tahunan',
  'Total.miles.driven': 'Total Jarak Tercatat',
  'Annual.pct.driven': 'Proporsi Waktu Berkendara',
  'Avgdays.week': 'Rata-rata Hari/Minggu',
  // Pola harian (proporsi 0-1)
  'Pct.drive.mon': 'Senin',
  'Pct.drive.tue': 'Selasa',
  'Pct.drive.wed': 'Rabu',
  'Pct.drive.thr': 'Kamis',
  'Pct.drive.fri': 'Jumat',
  'Pct.drive.sat': 'Sabtu',
  'Pct.drive.sun': 'Minggu',
  'Pct.drive.wkday': 'Hari Kerja',
  'Pct.drive.wkend': 'Akhir Pekan',
  // Waktu & durasi sesi
  'Pct.drive.2hrs': 'Sesi > 2 Jam',
  'Pct.drive.3hrs': 'Sesi > 3 Jam',
  'Pct.drive.4hrs': 'Sesi > 4 Jam',
  'Pct.drive.rush am': 'Jam Sibuk Pagi',
  'Pct.drive.rush pm': 'Jam Sibuk Sore',
  // Akselerasi mendadak
  'Accel.06miles': 'Akselerasi ≥ 6 mph/s',
  'Accel.08miles': 'Akselerasi ≥ 8 mph/s',
  'Accel.09miles': 'Akselerasi ≥ 9 mph/s',
  'Accel.11miles': 'Akselerasi ≥ 11 mph/s',
  'Accel.12miles': 'Akselerasi ≥ 12 mph/s',
  'Accel.14miles': 'Akselerasi ≥ 14 mph/s',
  // Pengereman mendadak
  'Brake.06miles': 'Rem ≥ 6 mph/s',
  'Brake.08miles': 'Rem ≥ 8 mph/s',
  'Brake.09miles': 'Rem ≥ 9 mph/s',
  'Brake.11miles': 'Rem ≥ 11 mph/s',
  'Brake.12miles': 'Rem ≥ 12 mph/s',
  'Brake.14miles': 'Rem ≥ 14 mph/s',
  // Intensitas belok
  'Left.turn.intensity08': 'Belok Kiri lvl 8',
  'Left.turn.intensity09': 'Belok Kiri lvl 9',
  'Left.turn.intensity10': 'Belok Kiri lvl 10',
  'Left.turn.intensity11': 'Belok Kiri lvl 11',
  'Left.turn.intensity12': 'Belok Kiri lvl 12',
  'Right.turn.intensity08': 'Belok Kanan lvl 8',
  'Right.turn.intensity09': 'Belok Kanan lvl 9',
  'Right.turn.intensity10': 'Belok Kanan lvl 10',
  'Right.turn.intensity11': 'Belok Kanan lvl 11',
  'Right.turn.intensity12': 'Belok Kanan lvl 12',
};

const _units = <String, String>{
  'Insured.age': 'tahun',
  'Car.age': 'tahun',
  'Years.noclaims': 'tahun',
  'Duration': 'hari',
  'Annual.miles.drive': 'mil/th',
  'Total.miles.driven': 'mil',
  'Annual.pct.driven': '0–1',
  'Avgdays.week': 'hari/mgg',
  'Pct.drive.mon': '0–1', 'Pct.drive.tue': '0–1', 'Pct.drive.wed': '0–1',
  'Pct.drive.thr': '0–1', 'Pct.drive.fri': '0–1', 'Pct.drive.sat': '0–1',
  'Pct.drive.sun': '0–1', 'Pct.drive.wkday': '0–1', 'Pct.drive.wkend': '0–1',
  'Pct.drive.2hrs': '0–1', 'Pct.drive.3hrs': '0–1', 'Pct.drive.4hrs': '0–1',
  'Pct.drive.rush am': '0–1', 'Pct.drive.rush pm': '0–1',
  'Accel.06miles': 'per 1000 mi', 'Accel.08miles': 'per 1000 mi', 'Accel.09miles': 'per 1000 mi',
  'Accel.11miles': 'per 1000 mi', 'Accel.12miles': 'per 1000 mi', 'Accel.14miles': 'per 1000 mi',
  'Brake.06miles': 'per 1000 mi', 'Brake.08miles': 'per 1000 mi', 'Brake.09miles': 'per 1000 mi',
  'Brake.11miles': 'per 1000 mi', 'Brake.12miles': 'per 1000 mi', 'Brake.14miles': 'per 1000 mi',
  'Left.turn.intensity08': 'per 1000 mi', 'Left.turn.intensity09': 'per 1000 mi',
  'Left.turn.intensity10': 'per 1000 mi', 'Left.turn.intensity11': 'per 1000 mi',
  'Left.turn.intensity12': 'per 1000 mi',
  'Right.turn.intensity08': 'per 1000 mi', 'Right.turn.intensity09': 'per 1000 mi',
  'Right.turn.intensity10': 'per 1000 mi', 'Right.turn.intensity11': 'per 1000 mi',
  'Right.turn.intensity12': 'per 1000 mi',
};

/// Friendly label; falls back to a humanised version of the raw key.
String featureLabel(String key) => _labels[key] ?? _humanise(key);

/// Unit suffix (e.g. `tahun`), or null if none.
String? featureUnit(String key) => _units[key];

String _humanise(String key) => key
    .replaceAll('.', ' ')
    .replaceAll('_', ' ')
    .split(' ')
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// A collapsible section of the input form.
class FeatureSection {
  final String title;
  final IconData icon;
  final bool expandedByDefault;
  final List<String> keys;
  const FeatureSection(this.title, this.icon, this.expandedByDefault, this.keys);
}

/// Ordered section templates. `keys` may mix categorical and numeric feature
/// names; the form decides which widget to render from the contract.
/// Features a human can plausibly know/estimate (policy + profile). Everything
/// else is device-measured telematics that should arrive via preset or import,
/// not manual entry. Drives the human/telematics split in the form.
const humanInputKeys = <String>{
  'Insured.sex', 'Marital', 'Car.use', 'Region',
  'Insured.age', 'Car.age', 'Credit.score', 'Years.noclaims',
  'Territory', 'Duration', 'Annual.miles.drive', 'Avgdays.week',
};

const _sections = <FeatureSection>[
  FeatureSection('Profil & Polis', Icons.person_outline, true, [
    'Insured.sex', 'Marital', 'Car.use', 'Region',
    'Insured.age', 'Car.age', 'Credit.score', 'Years.noclaims',
    'Territory', 'Duration', 'Annual.miles.drive', 'Avgdays.week',
  ]),
  FeatureSection('Jarak Tercatat', Icons.route_outlined, false, [
    'Total.miles.driven', 'Annual.pct.driven',
  ]),
  FeatureSection('Pola Harian', Icons.calendar_month_outlined, false, [
    'Pct.drive.mon', 'Pct.drive.tue', 'Pct.drive.wed', 'Pct.drive.thr',
    'Pct.drive.fri', 'Pct.drive.sat', 'Pct.drive.sun',
    'Pct.drive.wkday', 'Pct.drive.wkend',
  ]),
  FeatureSection('Waktu & Durasi Sesi', Icons.schedule_outlined, false, [
    'Pct.drive.2hrs', 'Pct.drive.3hrs', 'Pct.drive.4hrs',
    'Pct.drive.rush am', 'Pct.drive.rush pm',
  ]),
  FeatureSection('Akselerasi Mendadak', Icons.speed_outlined, false, [
    'Accel.06miles', 'Accel.08miles', 'Accel.09miles',
    'Accel.11miles', 'Accel.12miles', 'Accel.14miles',
  ]),
  FeatureSection('Pengereman Mendadak', Icons.warning_amber_outlined, false, [
    'Brake.06miles', 'Brake.08miles', 'Brake.09miles',
    'Brake.11miles', 'Brake.12miles', 'Brake.14miles',
  ]),
  FeatureSection('Intensitas Belok', Icons.u_turn_right_outlined, false, [
    'Left.turn.intensity08', 'Left.turn.intensity09', 'Left.turn.intensity10',
    'Left.turn.intensity11', 'Left.turn.intensity12',
    'Right.turn.intensity08', 'Right.turn.intensity09', 'Right.turn.intensity10',
    'Right.turn.intensity11', 'Right.turn.intensity12',
  ]),
];

/// Builds the sections for the given feature set, keeping only keys that exist
/// and appending any leftover (e.g. after retraining) into a final "Lainnya"
/// section so nothing is ever dropped from the form.
List<FeatureSection> groupFeatures(Set<String> available) {
  final used = <String>{};
  final result = <FeatureSection>[];

  for (final s in _sections) {
    final keys = s.keys.where(available.contains).toList();
    if (keys.isEmpty) continue;
    used.addAll(keys);
    result.add(FeatureSection(s.title, s.icon, s.expandedByDefault, keys));
  }

  final leftover = available.where((k) => !used.contains(k)).toList()..sort();
  if (leftover.isNotEmpty) {
    result.add(FeatureSection('Lainnya', Icons.more_horiz, false, leftover));
  }
  return result;
}
