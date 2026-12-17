from datetime import datetime, timedelta, timezone
from hashlib import sha256

from firebase_admin import firestore, messaging
from google.cloud.firestore_v1.base_query import FieldFilter


PKT = timezone(timedelta(hours=5))


class CancellationError(Exception):

    def __init__(self, message, status=409):
        super().__init__(message)
        self.status = status


# ==========================================
# CANCEL RESERVATION USING TRANSACTION
# ==========================================

@firestore.transactional
def cancel_reservation(
    transaction,
    db,
    reservation_id,
    caller_uid,
    reason,
):

    caller = db.collection("users").document(
        caller_uid
    ).get(
        transaction=transaction
    ).to_dict() or {}

    role = caller.get("role")

    if role not in ["student", "faculty", "admin"]:
        raise CancellationError(
            "Campus access required.", 403
        )

    reservation_ref = db.collection(
        "reservations"
    ).document(reservation_id)

    snapshot = reservation_ref.get(
        transaction=transaction
    )

    if not snapshot.exists:
        raise CancellationError(
            "Reservation not found.", 404
        )

    reservation = snapshot.to_dict()

    owner_uid = reservation.get("requestedBy")

    if role != "admin" and owner_uid != caller_uid:
        raise CancellationError(
            "You cannot cancel another user's reservation.",
            403,
        )

    if (
        not isinstance(owner_uid, str)
        or not owner_uid
        or "/" in owner_uid
    ):
        raise CancellationError(
            "Invalid reservation owner."
        )

    status = reservation.get("status")

    # Prevent duplicate cancellation.

    if status == "cancelled":
        return {
            "alreadyCancelled": True,
            "recipients": {},
        }

    if status not in ["pending", "approved"]:
        raise CancellationError(
            "Only pending or approved reservations "
            "can be cancelled."
        )

    start = reservation.get("startAt")
    end = reservation.get("endAt")

    if (
        not isinstance(start, datetime)
        or not isinstance(end, datetime)
        or start.tzinfo is None
        or end.tzinfo is None
        or end <= start
    ):
        raise CancellationError(
            "Invalid reservation timing."
        )

    if start <= datetime.now(timezone.utc):
        raise CancellationError(
            "This reservation has already started."
        )

    # ======================================
    # CHECK CONFIRMED BOOKING LEDGER
    # ======================================

    ledger_ref = None
    remaining_bookings = None

    if status == "approved":

        local_start = start.astimezone(PKT)
        local_end = end.astimezone(PKT)

        date_key = local_start.date().isoformat()

        ledger_ref = db.collection(
            "reservation_day_locks"
        ).document(date_key)

        ledger_snapshot = ledger_ref.get(
            transaction=transaction
        )

        if not ledger_snapshot.exists:
            raise CancellationError(
                "Booking ledger is missing."
            )

        ledger = ledger_snapshot.to_dict()

        bookings = ledger.get("bookings")

        if (
            ledger.get("date") != date_key
            or not isinstance(bookings, list)
            or any(
                not isinstance(item, dict)
                for item in bookings
            )
        ):
            raise CancellationError(
                "Booking ledger is invalid."
            )

        matching_bookings = [
            booking for booking in bookings
            if booking.get("reservationId")
            == reservation_id
        ]

        if len(matching_bookings) != 1:
            raise CancellationError(
                "Booking ledger mismatch. "
                "Administrator review required."
            )

        booking = matching_bookings[0]

        start_minutes = (
            local_start.hour * 60 +
            local_start.minute
        )

        end_minutes = (
            local_end.hour * 60 +
            local_end.minute
        )

        if (
            booking.get("roomId")
            != reservation.get("roomId")

            or booking.get("start") != start_minutes

            or booking.get("end") != end_minutes
        ):
            raise CancellationError(
                "Reservation details do not match "
                "the booking ledger."
            )

        # Release only this reservation.

        remaining_bookings = [
            booking for booking in bookings
            if booking.get("reservationId")
            != reservation_id
        ]

    # ======================================
    # NOTIFICATION RECIPIENTS
    # ======================================

    owner = db.collection("users").document(
        owner_uid
    ).get(
        transaction=transaction
    )

    admins = list(
        db.collection("users")
        .where(
            filter=FieldFilter(
                "role", "==", "admin"
            )
        )
        .limit(101)
        .stream(transaction=transaction)
    )

    if len(admins) > 100:
        raise CancellationError(
            "Administrator notification limit exceeded."
        )

    recipients = {}

    for admin in admins:

        recipients[admin.id] = {
            "title": "Reservation Cancelled",
            "body": (
                "A classroom reservation has been cancelled. "
                "Open Room Reservations for details."
            ),
        }

    if (
        owner.exists
        and owner.to_dict().get("role")
        in ["student", "faculty"]
    ):

        recipients[owner_uid] = {
            "title": "Reservation Cancelled",
            "body": (
                "Your classroom reservation has been cancelled. "
                "Open My Reservations for details."
            ),
        }

    # All reads are finished.
    # Begin atomic transaction writes.

    # ======================================
    # RELEASE CLASSROOM
    # ======================================

    if ledger_ref is not None:

        transaction.update(ledger_ref, {
            "bookings": remaining_bookings,

            "updatedAt":
                firestore.SERVER_TIMESTAMP,
        })

    # ======================================
    # UPDATE RESERVATION STATUS
    # ======================================

    transaction.update(reservation_ref, {

        "status": "cancelled",

        "previousStatus": status,

        "cancelledBy": caller_uid,

        "cancelledByRole": role,

        "cancellationReason": reason,

        "cancelledAt":
            firestore.SERVER_TIMESTAMP,
    })

    # ======================================
    # SAVE NOTIFICATION HISTORY
    # ======================================

    notification_id = sha256(
        f"reservation_cancelled_{reservation_id}"
        .encode()
    ).hexdigest()

    for uid, message in recipients.items():

        notification_ref = (
            db.collection("users")
            .document(uid)
            .collection("notifications")
            .document(notification_id)
        )

        transaction.create(notification_ref, {

            "title": message["title"],

            "body": message["body"],

            "type": "reservation_cancelled",

            "category": "reservation",

            "referenceId": reservation_id,

            "isRead": False,

            "deleted": False,

            "createdAt":
                firestore.SERVER_TIMESTAMP,
        })

    return {

        "alreadyCancelled": False,

        # The person performing cancellation
        # receives history but not another push.

        "recipients": {
            uid: message
            for uid, message in recipients.items()
            if uid != caller_uid
        },
    }


# ==========================================
# SEND FIREBASE PUSH NOTIFICATIONS
# ==========================================

def send_cancellation_notifications(
    db,
    recipients,
    reservation_id,
):

    sent_tokens = set()

    for uid, notification in recipients.items():

        try:

            devices = (
                db.collection("users")
                .document(uid)
                .collection("devices")
                .stream()
            )

            tokens = []

            for device in devices:

                token = device.to_dict().get("token")

                if (
                    isinstance(token, str)
                    and token
                    and token not in sent_tokens
                ):
                    tokens.append(token)
                    sent_tokens.add(token)

            if not tokens:

                print(
                    "[CANCELLATION] No registered devices."
                )

                continue

            for index in range(0, len(tokens), 500):

                batch = tokens[index:index + 500]

                message = messaging.MulticastMessage(

                    tokens=batch,

                    notification=messaging.Notification(

                        title=notification["title"],

                        body=notification["body"],
                    ),

                    data={

                        "type": "reservation_cancelled",

                        "referenceId": reservation_id,
                    },
                )

                response = (
                    messaging.send_each_for_multicast(
                        message
                    )
                )

                print(
                    "[CANCELLATION FCM]",
                    "| Successful:",
                    response.success_count,
                    "| Failed:",
                    response.failure_count,
                )

        except Exception as error:

            print(
                "[CANCELLATION FCM ERROR]",
                type(error).__name__,
            )