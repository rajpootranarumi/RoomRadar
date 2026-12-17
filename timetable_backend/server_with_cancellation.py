import re

from flask import request, jsonify
from firebase_admin import auth

from server import app, db

from reservation_cancellation import (
    CancellationError,
    cancel_reservation,
    send_cancellation_notifications,
)


ALLOWED_ORIGINS = {
    "http://localhost:8080",
    "http://127.0.0.1:8080",
}


# ==========================================
# VERIFY FIREBASE USER
# ==========================================

def require_verified_user():

    origin = request.headers.get("Origin")

    if origin and origin not in ALLOWED_ORIGINS:
        raise CancellationError(
            "Origin not allowed.", 403
        )

    authorization = request.headers.get(
        "Authorization", ""
    )

    if not authorization.startswith("Bearer "):
        raise CancellationError(
            "Authentication required.", 401
        )

    token = authorization[7:].strip()

    try:

        decoded = auth.verify_id_token(
            token,
            check_revoked=True,
        )

    except Exception:

        raise CancellationError(
            "Invalid or expired login session.", 401
        )

    if decoded.get("email_verified") is not True:

        raise CancellationError(
            "Email verification required.", 403
        )

    return decoded["uid"]


# ==========================================
# RESERVATION CANCELLATION ENDPOINT
# ==========================================

def cancellation_endpoint(reservation_id):

    if request.method == "OPTIONS":
        return "", 204

    try:

        caller_uid = require_verified_user()

        if not re.fullmatch(
            r"[A-Za-z0-9]{20}",
            reservation_id,
        ):
            raise CancellationError(
                "Invalid reservation ID.", 400
            )

        payload = request.get_json(silent=True)

        if not isinstance(payload, dict):
            raise CancellationError(
                "Invalid request body.", 400
            )

        reason = payload.get("reason")

        if (
            not isinstance(reason, str)
            or not reason.strip()
            or len(reason.strip()) > 1000
        ):
            raise CancellationError(
                "Enter a cancellation reason "
                "of 1 to 1000 characters.",
                400,
            )

        transaction = db.transaction(
            max_attempts=5
        )

        result = cancel_reservation(
            transaction,
            db,
            reservation_id,
            caller_uid,
            reason.strip(),
        )

        if result["alreadyCancelled"]:

            return jsonify({

                "status": "cancelled",

                "message":
                    "Reservation is already cancelled.",
            })

        print(
            "[RESERVATION CANCELLED]",
            reservation_id,
        )

        # Push delivery is separate from the
        # successful database transaction.

        send_cancellation_notifications(
            db,
            result["recipients"],
            reservation_id,
        )

        return jsonify({

            "status": "cancelled",

            "message":
                "Reservation cancelled successfully.",
        })

    except CancellationError as error:

        return jsonify({

            "error": str(error),

        }), error.status

    except Exception:

        app.logger.exception(
            "Reservation cancellation failed"
        )

        return jsonify({

            "error": (
                "Unable to confirm cancellation. "
                "Refresh the reservation status."
            ),

        }), 500


# ==========================================
# REGISTER CANCELLATION ROUTE
# ==========================================

cancel_route = (
    "/reservations/<reservation_id>/cancel"
)

existing_route = next(

    (
        rule for rule in app.url_map.iter_rules()
        if rule.rule == cancel_route
        and "POST" in rule.methods
    ),

    None,
)

if existing_route is None:

    app.add_url_rule(

        cancel_route,

        endpoint="reservation_cancellation",

        view_func=cancellation_endpoint,

        methods=["POST", "OPTIONS"],
    )

else:

    # Supports users who already added the
    # cancellation route in the previous step.

    app.view_functions[
        existing_route.endpoint
    ] = cancellation_endpoint


# ==========================================
# CANCELLATION HEALTH CHECK
# ==========================================

@app.get("/cancellation-health")
def cancellation_health():

    return jsonify({

        "status": "running",

        "module": "Reservation cancellation",

        "classroomRelease": True,

        "notificationHistory": True,

        "pushNotifications": True,
    })


# ==========================================
# START COMPLETE PYTHON SERVER
# ==========================================

if __name__ == "__main__":

    print("=" * 50)

    print("RoomRadar Pro Backend")

    print("PDF Timetable Processing: Enabled")

    print("Reservation Approval: Enabled")

    print("Reservation Cancellation: Enabled")

    print("Automatic Classroom Release: Enabled")

    print("API: http://127.0.0.1:5000")

    print("=" * 50)

    app.run(

        host="127.0.0.1",

        port=5000,

        debug=False,
    )