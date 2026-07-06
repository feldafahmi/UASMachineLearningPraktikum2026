"""
Flask API for driver-risk scoring (NumPy inference, no TensorFlow — cPanel/WSGI
friendly). The Flutter app calls this in "Cloud" mode; results are identical to
its on-device "Offline" mode.

Endpoints:
  GET  /api/health            -> liveness + available modes
  GET  /api/modes             -> per-mode metadata (features, threshold)
  POST /api/predict           -> {mode, numeric:{...}, categorical:{...}} -> score

Local run:  python backend/app.py     (dev server on :5000)
Production: served by Passenger via passenger_wsgi.py, or gunicorn.
"""
from flask import Flask, request, jsonify

from inference import ModelRunner

app = Flask(__name__)
runner = ModelRunner()  # loaded once at import; reused across requests


@app.after_request
def cors(resp):
    # Permissive CORS so the app (and browser testing) can call from anywhere.
    resp.headers["Access-Control-Allow-Origin"] = "*"
    resp.headers["Access-Control-Allow-Headers"] = "Content-Type"
    resp.headers["Access-Control-Allow-Methods"] = "GET, POST, OPTIONS"
    return resp


@app.route("/api/health")
def health():
    return jsonify(status="ok", modes=runner.mode_ids())


@app.route("/api/modes")
def modes():
    out = []
    for mid in runner.mode_ids():
        c = runner.modes[mid]["contract"]
        out.append({
            "id": mid,
            "n_features": len(c["feature_order"]),
            "threshold": float(next(iter(c["thresholds"].values()))),
        })
    return jsonify(modes=out)


@app.route("/api/predict", methods=["POST", "OPTIONS"])
def predict():
    if request.method == "OPTIONS":
        return ("", 204)
    body = request.get_json(silent=True) or {}
    mode = body.get("mode") or runner.mode_ids()[0]
    if mode not in runner.modes:
        return jsonify(error=f"unknown mode '{mode}'",
                       available=runner.mode_ids()), 400
    try:
        result = runner.predict(mode, body.get("numeric", {}),
                                body.get("categorical", {}))
    except Exception as e:  # malformed payload, etc.
        return jsonify(error=str(e)), 400
    return jsonify(result)


@app.route("/")
def index():
    return jsonify(service="driver-risk-api", endpoints=["/api/health", "/api/modes", "/api/predict"])


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)
