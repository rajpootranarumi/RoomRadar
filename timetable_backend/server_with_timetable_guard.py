import re

from flask import jsonify, request

from server_with_cancellation import (
    app,
    db,
    require_verified_user,
    CancellationError,
)

from timetable_publication import (
    PublicationError,
    process_timetable_publication,
)


# ==========================================
# TIMETABLE PUBLICATION API
# ==========================================

@app.route(

    "/timetables/<version_id>/<action>",

    methods=["POST", "OPTIONS"],
)
def timetable_publication(
    version_id,
    action,
):

    if request.method == "OPTIONS":
        return "", 204

    try:

        # Verify Firebase authentication.

        admin_uid = require_verified_user()

        # Validate timetable version ID.

        if not re.fullmatch(

            r"[A-Za-z0-9]{20}",

            version_id,
        ):

            raise PublicationError(

                "Invalid timetable version ID.",

                400,
            )

        # Supported operations:
        # preview and activate.

        if action not in [

            "preview",

            "activate",
        ]:

            raise PublicationError(

                "Invalid timetable operation.",

                400,
            )

        transaction = db.transaction(

            max_attempts=5
        )

        result = process_timetable_publication(

            transaction,

            db,

            version_id,

            admin_uid,

            activate=(
                action == "activate"
            ),
        )

        if not result["canPublish"]:

            print(

                "[TIMETABLE BLOCKED]",

                version_id,

                "| Conflicts:",

                result["conflictCount"],
            )

            return jsonify(result), 409

        print(

            "[TIMETABLE]",

            result["status"],

            "| Version:",

            version_id,

            "| Checked bookings:",

            result["checkedBookings"],
        )

        return jsonify(result)

    except (
        PublicationError,
        CancellationError,
    ) as error:

        return jsonify({

            "error": str(error),

            "canPublish": False,
        }), error.status

    except Exception:

        app.logger.exception(
            "Timetable publication failed"
        )

        return jsonify({

            "error": (
                "Unable to validate timetable publication. "
                "Refresh the active timetable before retrying."
            ),

            "canPublish": False,

        }), 500


# ==========================================
# TIMETABLE GUARD HEALTH CHECK
# ==========================================

@app.get("/publication-health")
def publication_health():

    return jsonify({

        "status": "running",

        "module":
            "Timetable publication protection",

        "roomConflictProtection": True,

        "teacherConflictProtection": True,

        "sectionConflictProtection": True,

        "missingResourceProtection": True,

        "transactionSafety": True,
    })


# ==========================================
# START COMPLETE BACKEND
# ==========================================

if __name__ == "__main__":

    print("=" * 55)

    print("RoomRadar Pro Backend")

    print("PDF Timetable Processing: Enabled")

    print("Reservation Approval: Enabled")

    print("Reservation Cancellation: Enabled")

    print("Automatic Classroom Release: Enabled")

    print("Timetable Publication Protection: Enabled")

    print("Classroom Conflict Detection: Enabled")

    print("Teacher Conflict Detection: Enabled")

    print("Section Conflict Detection: Enabled")

    print("API: http://127.0.0.1:5000")

    print("=" * 55)

    app.run(

        host="127.0.0.1",

        port=5000,

        debug=False,
    )