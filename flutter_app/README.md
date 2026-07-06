# Driver Risk App — Flutter Deployment

On-device (offline) Flutter GUI for the **best model (MLP)** trained in the ML pipeline.
Loads `MLP.tflite` + `preprocessing.json` from bundled assets, runs inference locally, and
shows a risk probability + thresholded label.

## Architecture

```
Form input (raw 56 features)
  └─ Preprocessor.buildVector()   clip Car.age → assemble feature_order → scale numeric / one-hot
      └─ RiskClassifier.predict()  TFLite Interpreter (singleton) → sigmoid prob
          └─ RiskResult            prob ≥ threshold (0.844) → Berisiko / Tidak Berisiko
```

| Layer | File |
|---|---|
| Deployment contract (`preprocessing.json`) | `lib/ml/preprocessing_contract.dart` |
| Preprocessing (mirrors `src/train_eval.py`, pure Dart) | `lib/ml/preprocessor.dart` |
| Model lifecycle (load once, reuse, dispose) | `lib/ml/risk_classifier.dart` |
| Input / result models | `lib/models/` |
| Form + result UI | `lib/ui/` |
| Assets (model + contract + fixtures) | `assets/model/` |

## Correctness guarantee

`test/golden_preprocessor_test.dart` asserts the Dart preprocessor reproduces, within 1e-4,
the exact scaled vectors Python produced for real test rows. Regenerate fixtures after any
retraining with `python ../src/make_golden_fixture.py` (writes `outputs/models/golden_fixtures.json`),
then copy it into `assets/model/`.

```bash
flutter pub get
flutter test          # runs the golden test (no device needed)
flutter run           # requires an Android device/emulator for on-device TFLite inference
```

## Updating the model

Retraining only requires swapping two assets — **no Dart changes**:
`assets/model/MLP.tflite` and `assets/model/preprocessing.json`. Keep them as a matched pair
(the scaler params in the JSON must be the ones the `.tflite` was trained with) and rerun the
golden test.
