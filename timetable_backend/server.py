import os
import re

import firebase_admin

from firebase_admin import auth, credentials, firestore
from flask import Flask, request, jsonify

from parser import parse_pdf

from reservation_approval import (
    process_decision,
    ReservationError,
)


app = Flask(__name__)

app.config["MAX_CONTENT_LENGTH"] = 10 * 1024 * 1024

PROJECT_ID = os.environ.get(
    "ROOMRADAR_PROJECT_ID",
    "roomradar-48c41",
)

ALLOWED_ORIGINS = {
    "http://localhost:8080",
    "http://127.0.0.1:8080",
}

# ==========================================
# FIREBASE INITIALIZATION
# ==========================================

firebase_admin.initialize_app(
    credentials.ApplicationDefault(),
    {"projectId": PROJECT_ID},
)

db = firestore.client()


# ==========================================
# CORS CONFIGURATION
# ==========================================

@app.after_request
def add_cors_headers(response):

    origin = request.headers.get("Origin")

    if origin in ALLOWED_ORIGINS:

        response.headers[
            "Access-Control-Allow-Origin"
        ] = origin

        response.headers[
            "Access-Control-Allow-Headers"
        ] = "Authorization, Content-Type"

        response.headers[
            "Access-Control-Allow-Methods"
        ] = "POST, GET, OPTIONS"

        response.headers["Vary"] = "Origin"

    return response


# ==========================================
# ADMIN AUTHENTICATION
# ==========================================

def require_admin():

    origin = request.headers.get("Origin")

    if origin and origin not in ALLOWED_ORIGINS:
        raise ReservationError(
            "Origin not allowed.", 403
        )

    authorization = request.headers.get(
        "Authorization", ""
    )

    if not authorization.startswith("Bearer "):
        raise ReservationError(
            "Authentication required.", 401
        )

    token = authorization[7:].strip()

    try:
        decoded = auth.verify_id_token(
            token,
            check_revoked=True,
        )

    except Exception:
        raise ReservationError(
            "Invalid or expired authentication.", 401
        )

    if decoded.get("email_verified") is not True:
        raise ReservationError(
            "Email verification required.", 403
        )

    uid = decoded["uid"]

    user = db.collection("users").document(
        uid
    ).get().to_dict() or {}

    if user.get("role") != "admin":
        raise ReservationError(
            "Administrator access required.", 403
        )

    return uid


# ==========================================
# HEALTH CHECK
# ==========================================

@app.get("/health")
def health():

    return jsonify({
        "status": "running",
        "service": "RoomRadar Timetable Backend",
        "modules": [
            "PDF timetable processing",
            "Reservation approval",
        ],
    })


# ==========================================
# PDF TIMETABLE PROCESSING
# ==========================================

@app.route(
    "/parse-timetable",
    methods=["POST", "OPTIONS"],
)
def parse_timetable():

    if request.method == "OPTIONS":
        return "", 204

    try:

        require_admin()

        raw = request.get_data()

        if not raw.startswith(b"%PDF-"):
            return jsonify({
                "error": "Please upload a valid PDF file."
            }), 400

        filename = request.args.get(
            "filename",
            "timetable.pdf",
        ).replace(
            "\\", "/"
        ).split("/")[-1][:150]

        data = parse_pdf(raw, filename)

        print(
            "Timetable extracted:",
            data["semester"],
            "| Rooms:",
            len(data["rooms"]),
            "| Lectures:",
            len(data["events"]),
        )

        return jsonify(data)

    except ReservationError as error:

        return jsonify({
            "error": str(error)
        }), error.status

    except ValueError as error:

        return jsonify({
            "error": str(error)
        }), 400

    except Exception:

        app.logger.exception(
            "PDF extraction failed"
        )

        return jsonify({
            "error": "Unable to process this PDF."
        }), 500


# ==========================================
# ADMIN RESERVATION DECISION API
# ==========================================

@app.route(
    "/reservations/<reservation_id>/decision",
    methods=["POST", "OPTIONS"],
)
def reservation_decision(reservation_id):

    if request.method == "OPTIONS":
        return "", 204

    try:

        admin_uid = require_admin()

        if not re.fullmatch(
            r"[A-Za-z0-9]{20}",
            reservation_id,
        ):
            raise ReservationError(
                "Invalid reservation ID.", 400
            )

        payload = request.get_json(silent=True)

        if not isinstance(payload, dict):
            raise ReservationError(
                "Invalid request body.", 400
            )

        decision = payload.get("decision")
        note = payload.get("note", "")

        if decision not in ["approved", "rejected"]:
            raise ReservationError(
                "Invalid reservation decision.", 400
            )

        if not isinstance(note, str):
            raise ReservationError(
                "Invalid decision note.", 400
            )

        note = note.strip()

        if len(note) > 1000:
            raise ReservationError(
                "Decision note is too long.", 400
            )

        if decision == "rejected" and not note:
            raise ReservationError(
                "Rejection reason is required.", 400
            )

        transaction = db.transaction(
            max_attempts=5
        )

        result = process_decision(
            transaction,
            db,
            reservation_id,
            admin_uid,
            decision,
            note,
        )

        print(
            "Reservation:",
            reservation_id,
            "| Decision:",
            result["status"],
        )

        return jsonify(result)

    except ReservationError as error:

        return jsonify({
            "error": str(error)
        }), error.status

    except Exception:

        app.logger.exception(
            "Reservation processing failed"
        )

        return jsonify({
            "error": (
                "Unable to process reservation. "
                "Refresh the request status before retrying."
            )
        }), 500


# ==========================================
# START SERVER
# ==========================================

if __name__ == "__main__":

    print("=" * 50)
    print("RoomRadar Backend")
    print("Project:", PROJECT_ID)
    print("PDF Timetable Processing: Enabled")
    print("Reservation Approval: Enabled")
    print("API: http://127.0.0.1:5000")
    print("=" * 50)

    app.run(
        host="127.0.0.1",
        port=5000,
        debug=False,
    )