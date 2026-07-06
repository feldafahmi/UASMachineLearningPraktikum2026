"""
Proves the NumPy backend reproduces the on-device model. Golden fixtures were
generated from the .tflite (see src/make_golden_fixture.py); here we feed the
same raw inputs through the backend and check both the scaled vector and the
output probability match. If this passes, cloud inference == on-device.

Run:  python backend/test_inference.py   (or: pytest backend/test_inference.py)
"""
import os
import json
import numpy as np

from inference import ModelRunner, MODELS_DIR


def _check():
    runner = ModelRunner()
    manifest = json.load(open(os.path.join(MODELS_DIR, "backend_modes.json")))
    total = 0
    for m in manifest["modes"]:
        mode_id = m["id"]
        golden = json.load(open(os.path.join(MODELS_DIR, m["fixtures"])))
        for fx in golden["fixtures"]:
            numeric = {k: float(v) for k, v in fx["inputs"]["numeric"].items()}
            categorical = {k: str(v) for k, v in fx["inputs"]["categorical"].items()}

            vec = runner.vectorize(mode_id, numeric, categorical)
            expected_vec = np.array(fx["expected_vector"], dtype=np.float64)
            assert vec.shape == expected_vec.shape, f"{mode_id} shape mismatch"
            max_vec_err = float(np.max(np.abs(vec - expected_vec)))
            assert max_vec_err < 1e-4, f"{mode_id} row {fx['row_index']} vec err {max_vec_err}"

            out = runner.predict(mode_id, numeric, categorical)
            prob_err = abs(out["probability"] - fx["expected_prob"])
            assert prob_err < 2e-2, \
                f"{mode_id} row {fx['row_index']} prob {out['probability']:.4f} " \
                f"vs {fx['expected_prob']:.4f} (err {prob_err:.4f})"
            total += 1
        print(f"[OK] mode '{mode_id}': {len(golden['fixtures'])} fixtures match "
              f"(vec<1e-4, prob<2e-2)")
    print(f"[PASS] {total} fixtures verified — backend == on-device")


def test_backend_matches_golden():
    _check()


if __name__ == "__main__":
    _check()
