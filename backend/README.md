# Driver Risk API (Flask + NumPy)

Cloud scoring backend for the Flutter app's **Cloud mode**. Runs the exact same
models as on-device, but inference happens server-side with **NumPy only** — no
TensorFlow — so it deploys on lightweight/shared hosting (cPanel + Passenger).

Results are byte-compatible with the on-device `.tflite` (verified against the
golden fixtures in `test_inference.py`).

## Endpoints

| Method | Path | Body / result |
|---|---|---|
| GET | `/api/health` | `{status, modes}` |
| GET | `/api/modes` | per-mode `{id, n_features, threshold}` |
| POST | `/api/predict` | `{mode, numeric:{...}, categorical:{...}}` → `{probability, threshold, is_risky, label, mode, n_features}` |

`mode` is `"lengkap"` (56 features) or `"cepat"` (28). `numeric` is keyed by feature
name, `categorical` by column (`Insured.sex`, `Marital`, `Car.use`, `Region`).

## Regenerating model assets

Weights are dumped from the trained models (no TF needed at runtime):

```bash
python src/export_weights.py     # writes backend/models/*.npz + *_arch.json + contracts + fixtures
```

`backend/models/` is self-contained; the server never imports TensorFlow.

## Run locally

```bash
pip install -r backend/requirements.txt
python backend/app.py                    # dev server on http://localhost:5000
python backend/test_inference.py         # verify cloud == on-device (16 fixtures)
```

## Deploy on cPanel (Setup Python App)

1. **Upload** the `backend/` folder (including `models/`) to your account, e.g. `~/driver-risk-api`.
2. cPanel → **Setup Python App** → Create Application:
   - Python version: 3.9+；Application root: `driver-risk-api`；Application URL: e.g. `api.yourdomain.com` or `yourdomain.com/api`.
   - Application startup file: `passenger_wsgi.py`；Application Entry point: `application`.
3. In the app's virtualenv, install deps: add `Flask` and `numpy` via the UI's *Configure* → *pip install*, or over SSH:
   ```bash
   source ~/virtualenv/driver-risk-api/3.9/bin/activate && cd ~/driver-risk-api
   pip install -r requirements.txt
   ```
4. **Restart** the app from cPanel. Test: `https://<your-url>/api/health`.

Notes:
- Passenger is **WSGI**; that is why this uses **Flask**, not FastAPI (ASGI).
- Do **not** install TensorFlow on shared hosting — it is unnecessary here and usually exceeds memory limits.
- If your models change, re-run `export_weights.py` and re-upload `backend/models/`.
