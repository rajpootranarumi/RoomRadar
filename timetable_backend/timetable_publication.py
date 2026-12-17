from datetime import datetime, timedelta, timezone

from firebase_admin import firestore


PKT = timezone(timedelta(hours=5))

WEEKDAYS = [
    "monday",
    "tuesday",
    "wednesday",
    "thursday",
    "friday",
    "saturday",
    "sunday",
]

MAX_CONFLICT_DETAILS = 50


class PublicationError(Exception):

    def __init__(
        self,
        message,
        status=409,
    ):

        super().__init__(message)

        self.status = status


# ==========================================
# NORMALIZATION HELPERS
# ==========================================

def normalize(value):

    if not isinstance(value, str):
        return ""

    return " ".join(
        value.strip().casefold().split()
    )


def normalize_day(value):

    day = normalize(value)

    for weekday in WEEKDAYS:

        if day in [
            weekday,
            weekday[:3],
        ]:
            return weekday

    return ""


# ==========================================
# VALIDATE TIME INTERVAL
# ==========================================

def valid_interval(start, end):

    return (
        type(start) is int

        and type(end) is int

        and 0 <= start < end <= 1440
    )


# ==========================================
# CHECK TIME OVERLAP
# ==========================================

def overlaps(
    first_start,
    first_end,
    second_start,
    second_end,
):

    return (
        first_start < second_end

        and second_start < first_end
    )


# ==========================================
# FORMAT TIME
# ==========================================

def format_time(minutes):

    hour = minutes // 60

    minute = minutes % 60

    return f"{hour:02d}:{minute:02d}"


# ==========================================
# VALIDATE CANDIDATE TIMETABLE
# ==========================================

def prepare_timetable(version):

    events = version.get("events")

    rooms = version.get("rooms")

    event_count = version.get("eventCount")

    if (
        not isinstance(events, list)

        or not events

        or len(events) > 2000

        or event_count != len(events)

        or not isinstance(rooms, list)

        or not rooms

        or len(rooms) > 500
    ):

        raise PublicationError(
            "Candidate timetable is invalid."
        )

    room_names = set()

    for room in rooms:

        if not isinstance(room, dict):

            raise PublicationError(
                "Invalid classroom data."
            )

        room_name = normalize(
            room.get("id")
        )

        if not room_name:

            raise PublicationError(
                "Classroom identifier is missing."
            )

        if room_name in room_names:

            raise PublicationError(
                "Duplicate classroom identifier."
            )

        room_names.add(room_name)

    events_by_day = {
        day: []
        for day in WEEKDAYS
    }

    teachers = set()

    sections = set()

    for event in events:

        if not isinstance(event, dict):

            raise PublicationError(
                "Invalid timetable event."
            )

        day = normalize_day(
            event.get("day")
        )

        start = event.get("start")

        end = event.get("end")

        room = normalize(
            event.get("room")
        )

        teacher = normalize(
            event.get("teacher")
        )

        section = normalize(
            event.get("section")
        )

        if (
            not day

            or not room

            or room not in room_names

            or not valid_interval(start, end)
        ):

            raise PublicationError(
                "Candidate timetable contains an "
                "invalid lecture or classroom."
            )

        if teacher:
            teachers.add(teacher)

        if section:
            sections.add(section)

        events_by_day[day].append({

            "room": room,

            "teacher": teacher,

            "section": section,

            "start": start,

            "end": end,

            "subject": str(
                event.get("subject", "")
            ),

            "originalRoom": str(
                event.get("room", "")
            ),
        })

    # Ensure weekday coverage remains complete.

    for day in WEEKDAYS[:5]:

        if not events_by_day[day]:

            raise PublicationError(
                f"No timetable lectures found for {day}."
            )

    return {

        "rooms": room_names,

        "teachers": teachers,

        "sections": sections,

        "eventsByDay": events_by_day,
    }


# ==========================================
# CHECK APPROVED RESERVATION
# ==========================================

def check_booking(
    booking,
    booking_date,
    candidate,
):

    if not isinstance(booking, dict):

        raise PublicationError(
            "Invalid confirmed booking ledger."
        )

    reservation_id = booking.get(
        "reservationId"
    )

    room = normalize(
        booking.get("roomNumber")
    )

    teacher = normalize(
        booking.get("teacher")
    )

    section = normalize(
        booking.get("section")
    )

    start = booking.get("start")

    end = booking.get("end")

    if (
        not isinstance(reservation_id, str)

        or not reservation_id

        or not room

        or not teacher

        or not section

        or not valid_interval(start, end)
    ):

        raise PublicationError(
            "A confirmed reservation contains "
            "invalid scheduling data."
        )

    conflicts = []

    def add_conflict(
        conflict_type,
        message,
        lecture=None,
    ):

        conflict = {

            "reservationId": reservation_id,

            "date": booking_date.isoformat(),

            "room": booking.get("roomNumber"),

            "teacher": booking.get("teacher"),

            "section": booking.get("section"),

            "reservationTime": (
                f"{format_time(start)} - "
                f"{format_time(end)}"
            ),

            "type": conflict_type,

            "message": message,
        }

        if lecture is not None:

            conflict["lectureSubject"] = (
                lecture["subject"]
            )

            conflict["lectureRoom"] = (
                lecture["originalRoom"]
            )

            conflict["lectureTime"] = (

                f"{format_time(lecture['start'])} - "

                f"{format_time(lecture['end'])}"
            )

        conflicts.append(conflict)

    # ======================================
    # CHECK MISSING CLASSROOM
    # ======================================

    if room not in candidate["rooms"]:

        add_conflict(

            "missing_room",

            "An approved reservation uses a classroom "
            "missing from the candidate timetable.",
        )

    # ======================================
    # CHECK MISSING TEACHER
    # ======================================

    if teacher not in candidate["teachers"]:

        add_conflict(

            "missing_teacher",

            "An approved reservation uses a teacher "
            "missing from the candidate timetable.",
        )

    # ======================================
    # CHECK MISSING SECTION
    # ======================================

    if section not in candidate["sections"]:

        add_conflict(

            "missing_section",

            "An approved reservation uses a section "
            "missing from the candidate timetable.",
        )

    # ======================================
    # CHECK TIMETABLE OVERLAPS
    # ======================================

    day = WEEKDAYS[
        booking_date.weekday()
    ]

    for lecture in candidate["eventsByDay"][day]:

        if not overlaps(

            start,

            end,

            lecture["start"],

            lecture["end"],
        ):

            continue

        if lecture["room"] == room:

            add_conflict(

                "room_conflict",

                "The classroom is occupied by "
                "a regular lecture.",

                lecture,
            )

        if lecture["teacher"] == teacher:

            add_conflict(

                "teacher_conflict",

                "The teacher has another lecture "
                "during this reservation.",

                lecture,
            )

        if lecture["section"] == section:

            add_conflict(

                "section_conflict",

                "The section has another lecture "
                "during this reservation.",

                lecture,
            )

    return conflicts


# ==========================================
# TRANSACTION-SAFE PUBLICATION
# ==========================================

@firestore.transactional
def process_timetable_publication(
    transaction,
    db,
    version_id,
    admin_uid,
    activate=False,
):

    # ======================================
    # VERIFY ADMINISTRATOR ROLE
    # ======================================

    admin_snapshot = db.collection(
        "users"
    ).document(
        admin_uid
    ).get(
        transaction=transaction
    )

    admin = admin_snapshot.to_dict() or {}

    if admin.get("role") != "admin":

        raise PublicationError(

            "Administrator access required.",

            403,
        )

    # ======================================
    # READ CURRENT ACTIVE TIMETABLE
    # ======================================

    active_ref = db.collection(
        "app_config"
    ).document(
        "active_timetable"
    )

    active_snapshot = active_ref.get(
        transaction=transaction
    )

    active_data = (
        active_snapshot.to_dict() or {}
    )

    previous_version_id = active_data.get(
        "versionId"
    )

    # ======================================
    # LOAD CANDIDATE VERSION
    # ======================================

    version_ref = db.collection(
        "timetable_versions"
    ).document(
        version_id
    )

    version_snapshot = version_ref.get(
        transaction=transaction
    )

    if not version_snapshot.exists:

        raise PublicationError(

            "Timetable version not found.",

            404,
        )

    version = version_snapshot.to_dict()

    candidate = prepare_timetable(version)

    # ======================================
    # CHECK FUTURE APPROVED RESERVATIONS
    # ======================================

    now = datetime.now(PKT)

    today = now.date()

    current_minutes = (
        now.hour * 60 + now.minute
    )

    # Existing reservations can be made up to
    # 30 days in advance. Include an extra day
    # to cover a possible midnight boundary.

    date_map = {}

    references = []

    for offset in range(32):

        booking_date = today + timedelta(
            days=offset
        )

        date_key = booking_date.isoformat()

        date_map[date_key] = booking_date

        references.append(

            db.collection(
                "reservation_day_locks"
            ).document(date_key)
        )

    snapshots = list(

        db.get_all(

            references,

            transaction=transaction,
        )
    )

    conflicts = []

    conflict_count = 0

    checked_bookings = 0

    for snapshot in snapshots:

        if not snapshot.exists:
            continue

        ledger = snapshot.to_dict()

        booking_date = date_map[
            snapshot.id
        ]

        if ledger.get("date") != snapshot.id:

            raise PublicationError(
                "Confirmed booking ledger date mismatch."
            )

        bookings = ledger.get("bookings")

        if not isinstance(bookings, list):

            raise PublicationError(
                "Invalid confirmed booking ledger."
            )

        seen_reservations = set()

        for booking in bookings:

            if not isinstance(booking, dict):

                raise PublicationError(
                    "Invalid booking entry."
                )

            booking_id = booking.get(
                "reservationId"
            )

            if (
                not isinstance(booking_id, str)

                or not booking_id

                or booking_id in seen_reservations
            ):

                raise PublicationError(
                    "Invalid or duplicate booking identifier."
                )

            seen_reservations.add(booking_id)

            start = booking.get("start")

            end = booking.get("end")

            if not valid_interval(start, end):

                raise PublicationError(
                    "Invalid booking time interval."
                )

            # Ignore completed reservations.
            # Reservations currently in progress
            # and future reservations are protected.

            if (
                booking_date == today

                and end <= current_minutes
            ):
                continue

            checked_bookings += 1

            booking_conflicts = check_booking(

                booking,

                booking_date,

                candidate,
            )

            conflict_count += len(
                booking_conflicts
            )

            available_space = max(

                0,

                MAX_CONFLICT_DETAILS -
                len(conflicts),
            )

            conflicts.extend(

                booking_conflicts[
                    :available_space
                ]
            )

    # ======================================
    # BLOCK CONFLICTING PUBLICATION
    # ======================================

    if conflict_count > 0:

        return {

            "status": "blocked",

            "canPublish": False,

            "versionId": version_id,

            "activeVersionId":
                previous_version_id,

            "checkedBookings":
                checked_bookings,

            "conflictCount":
                conflict_count,

            "conflicts": conflicts,

            "message": (
                "Timetable publication blocked because "
                "it conflicts with confirmed reservations."
            ),
        }

    # ======================================
    # ACTIVATE SAFE TIMETABLE VERSION
    # ======================================

    if activate:

        # All transaction reads are complete.

        transaction.set(active_ref, {

            "versionId": version_id,

            "updatedAt":
                firestore.SERVER_TIMESTAMP,
        })

    return {

        "status": (
            "published"
            if activate
            else "ready"
        ),

        "canPublish": True,

        "versionId": version_id,

        "previousVersionId":
            previous_version_id,

        "checkedBookings":
            checked_bookings,

        "conflictCount": 0,

        "conflicts": [],

        "message": (

            "Timetable published successfully."

            if activate

            else "No reservation conflicts found."
        ),
    }