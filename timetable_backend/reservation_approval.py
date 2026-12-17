from datetime import datetime, timedelta, timezone

from firebase_admin import firestore


PKT = timezone(timedelta(hours=5))

WEEKDAYS = [
    "Monday",
    "Tuesday",
    "Wednesday",
    "Thursday",
    "Friday",
]


class ReservationError(Exception):

    def __init__(self, message, status=409):
        super().__init__(message)
        self.status = status


def normalize(value):
    return str(value).strip().upper()


def overlaps(start1, end1, start2, end2):
    return start1 < end2 and end1 > start2


def minutes(value):
    return value.hour * 60 + value.minute


def valid_text(value, limit):
    return (
        isinstance(value, str)
        and 0 < len(value.strip()) <= limit
    )


# ==========================================
# VALIDATE RESERVATION DETAILS
# ==========================================

def validate_request(data):

    limits = {
        "subject": 200,
        "teacher": 200,
        "section": 100,
        "roomNumber": 80,
        "roomId": 500,
        "reason": 1000,
        "requestedBy": 128,
    }

    for key, limit in limits.items():
        if not valid_text(data.get(key), limit):
            raise ReservationError(
                f"Invalid reservation field: {key}"
            )

    if "/" in data["roomId"] or "/" in data["requestedBy"]:
        raise ReservationError("Invalid document identifier.")

    attendees = data.get("attendees")

    if type(attendees) is not int or not 1 <= attendees <= 1000:
        raise ReservationError("Invalid seating requirement.")

    start = data.get("startAt")
    end = data.get("endAt")

    if not isinstance(start, datetime) or not isinstance(end, datetime):
        raise ReservationError("Invalid reservation timestamps.")

    if start.tzinfo is None or end.tzinfo is None:
        raise ReservationError("Missing timestamp timezone.")

    now = datetime.now(timezone.utc)

    if start <= now:
        raise ReservationError(
            "This reservation time has already passed."
        )

    if start > now + timedelta(days=30):
        raise ReservationError(
            "Reservation exceeds the 30-day booking window."
        )

    local_start = start.astimezone(PKT)
    local_end = end.astimezone(PKT)

    if (
        local_start.date() != local_end.date()
        or local_start.weekday() > 4
    ):
        raise ReservationError(
            "Reservations must be on one working day."
        )

    if (
        local_start.second != 0
        or local_end.second != 0
        or local_start.microsecond != 0
        or local_end.microsecond != 0
    ):
        raise ReservationError(
            "Reservation timings must use whole minutes."
        )

    duration = (end - start).total_seconds()

    if not 900 <= duration <= 14400:
        raise ReservationError(
            "Reservation duration must be 15 minutes to 4 hours."
        )

    return local_start, local_end


# ==========================================
# CHECK ACTIVE TIMETABLE
# ==========================================

def check_timetable(data, timetable, start, end):

    events = timetable.get("events")
    rooms = timetable.get("rooms")

    if not isinstance(events, list) or not isinstance(rooms, list):
        raise ReservationError(
            "Published timetable is incomplete."
        )

    if timetable.get("eventCount") != len(events):
        raise ReservationError(
            "Published timetable event count is invalid."
        )

    day = WEEKDAYS[start.weekday()]

    teacher = normalize(data["teacher"])
    section = normalize(data["section"])
    room = normalize(data["roomNumber"])

    registered_rooms = {
        normalize(item.get("id", ""))
        for item in rooms
        if isinstance(item, dict)
    }

    if room not in registered_rooms:
        raise ReservationError(
            "Classroom is not covered by the active timetable."
        )

    if not any(
        normalize(event.get("teacher", "")) == teacher
        for event in events
    ):
        raise ReservationError(
            "Teacher is no longer in the active timetable."
        )

    if not any(
        normalize(event.get("section", "")) == section
        for event in events
    ):
        raise ReservationError(
            "Section is no longer in the active timetable."
        )

    daily_events = [
        event for event in events
        if event.get("day") == day
    ]

    if not daily_events:
        raise ReservationError(
            "No timetable coverage for this weekday."
        )

    requested_start = minutes(start)
    requested_end = minutes(end)

    for event in daily_events:

        event_start = event.get("start")
        event_end = event.get("end")

        if (
            type(event_start) is not int
            or type(event_end) is not int
            or not 0 <= event_start < event_end <= 1440
        ):
            raise ReservationError(
                "Invalid lecture timing in published timetable."
            )

        if not overlaps(
            requested_start,
            requested_end,
            event_start,
            event_end,
        ):
            continue

        subject = event.get("subject", "Scheduled lecture")

        if normalize(event.get("room", "")) == room:
            raise ReservationError(
                f"Classroom conflict: {subject}"
            )

        if normalize(event.get("teacher", "")) == teacher:
            raise ReservationError(
                f"Teacher conflict: {subject}"
            )

        if normalize(event.get("section", "")) == section:
            raise ReservationError(
                f"Student section conflict: {subject}"
            )


# ==========================================
# TRANSACTION-SAFE ADMIN DECISION
# ==========================================

@firestore.transactional
def process_decision(
    transaction,
    db,
    reservation_id,
    admin_uid,
    decision,
    note,
):

    # Verify administrator role inside the transaction.

    admin_ref = db.collection("users").document(admin_uid)

    admin = admin_ref.get(
        transaction=transaction
    ).to_dict() or {}

    if admin.get("role") != "admin":
        raise ReservationError(
            "Administrator access required.", 403
        )

    request_ref = db.collection(
        "reservations"
    ).document(reservation_id)

    snapshot = request_ref.get(
        transaction=transaction
    )

    if not snapshot.exists:
        raise ReservationError(
            "Reservation request not found.", 404
        )

    data = snapshot.to_dict()

    if data.get("status") != "pending":
        raise ReservationError(
            "This reservation has already been processed."
        )

    # Rejection does not create a booking.

    if decision == "rejected":

        transaction.update(request_ref, {
            "status": "rejected",
            "reviewedBy": admin_uid,
            "reviewedAt": firestore.SERVER_TIMESTAMP,
            "decisionNote": note,
        })

        return {
            "status": "rejected",
            "message": "Reservation rejected successfully.",
        }

    # ======================================
    # APPROVAL VALIDATION
    # ======================================

    start, end = validate_request(data)

    requester_ref = db.collection(
        "users"
    ).document(data["requestedBy"])

    requester = requester_ref.get(
        transaction=transaction
    ).to_dict() or {}

    if (
        requester.get("role") not in ["student", "faculty"]
        or requester.get("role") != data.get("requesterRole")
    ):
        raise ReservationError(
            "Requester is no longer eligible."
        )

    # Always read the CURRENT active timetable.

    config = db.collection("app_config").document(
        "active_timetable"
    ).get(
        transaction=transaction
    ).to_dict() or {}

    version_id = config.get("versionId")

    if not version_id:
        raise ReservationError(
            "No active timetable is available."
        )

    timetable = db.collection(
        "timetable_versions"
    ).document(version_id).get(
        transaction=transaction
    ).to_dict()

    if not timetable:
        raise ReservationError(
            "Active timetable version is missing."
        )

    # Check current classroom details.

    room_ref = db.collection("rooms").document(
        data["roomId"]
    )

    room = room_ref.get(
        transaction=transaction
    ).to_dict()

    if not room:
        raise ReservationError("Classroom does not exist.")

    if normalize(room.get("roomNumber", "")) != normalize(
        data["roomNumber"]
    ):
        raise ReservationError(
            "Classroom information has changed."
        )

    if room.get("status") != "active":
        raise ReservationError(
            "Classroom is not operationally active."
        )

    capacity = room.get("capacity")

    if type(capacity) is not int or capacity < data["attendees"]:
        raise ReservationError(
            "Classroom capacity is insufficient or unknown."
        )

    # Check that the classroom name is unique.

    room_name = normalize(data["roomNumber"])

    matching_rooms = [
        item.id
        for item in db.collection("rooms").stream(
            transaction=transaction
        )
        if normalize(
            item.to_dict().get("roomNumber", "")
        ) == room_name
    ]

    if matching_rooms != [data["roomId"]]:
        raise ReservationError(
            "Classroom identifier is ambiguous."
        )

    building_id = room.get("buildingId")

    if building_id is not None:

        building = db.collection(
            "buildings"
        ).document(building_id).get(
            transaction=transaction
        ).to_dict() or {}

        if building.get("isActive") is not True:
            raise ReservationError(
                "Classroom building is inactive."
            )

    # Check regular timetable conflicts.

    check_timetable(
        data,
        timetable,
        start,
        end,
    )

    # ======================================
    # CHECK CONFIRMED BOOKINGS
    # ======================================

    date_key = start.date().isoformat()

    lock_ref = db.collection(
        "reservation_day_locks"
    ).document(date_key)

    lock_data = lock_ref.get(
        transaction=transaction
    ).to_dict() or {}

    bookings = lock_data.get("bookings", [])

    if not isinstance(bookings, list):
        raise ReservationError(
            "Daily booking ledger requires administrator review."
        )

    new_start = minutes(start)
    new_end = minutes(end)

    for booking in bookings:

        if not overlaps(
            new_start,
            new_end,
            booking["start"],
            booking["end"],
        ):
            continue

        if (
            booking["roomId"] == data["roomId"]
            or normalize(booking["roomNumber"]) == room_name
        ):
            raise ReservationError(
                "Classroom already has a confirmed reservation."
            )

        if normalize(booking["teacher"]) == normalize(
            data["teacher"]
        ):
            raise ReservationError(
                "Teacher already has a confirmed reservation."
            )

        if normalize(booking["section"]) == normalize(
            data["section"]
        ):
            raise ReservationError(
                "Student section already has a confirmed reservation."
            )

    # Keep the daily document within a practical size.

    if len(bookings) >= 500:
        raise ReservationError(
            "Daily reservation limit reached."
        )

    bookings.append({
        "reservationId": reservation_id,
        "roomId": data["roomId"],
        "roomNumber": data["roomNumber"],
        "teacher": data["teacher"],
        "section": data["section"],
        "start": new_start,
        "end": new_end,
    })

    # ======================================
    # ATOMIC WRITE
    # ======================================

    transaction.set(lock_ref, {
        "date": date_key,
        "bookings": bookings,
        "updatedAt": firestore.SERVER_TIMESTAMP,
    })

    transaction.update(request_ref, {
        "status": "approved",
        "reviewedBy": admin_uid,
        "reviewedAt": firestore.SERVER_TIMESTAMP,
        "decisionNote": note,
        "approvedVersionId": version_id,
    })

    return {
        "status": "approved",
        "message": "Reservation approved successfully.",
    }