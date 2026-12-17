const {
    initializeApp,
    applicationDefault
} = require("firebase-admin/app");

const {
    getFirestore,
    Timestamp
} = require("firebase-admin/firestore");

const {
    getMessaging
} = require("firebase-admin/messaging");

// ==========================================
// FIREBASE INITIALIZATION
// ==========================================

const projectId =
    process.env.ROOMRADAR_PROJECT_ID ||
    "roomradar-48c41";

const app = initializeApp({
    credential: applicationDefault(),
    projectId: projectId
});

const db = getFirestore(app);

const messaging = getMessaging(app);

// Only monitor events occurring after startup.

const startedAt = Timestamp.now();

const processedEvents = new Set();

let notificationQueue = Promise.resolve();

// ==========================================
// RETRIEVE USER DEVICE TOKENS
// ==========================================

async function getUserTokens(uid) {

    const snapshot = await db
        .collection("users")
        .doc(uid)
        .collection("devices")
        .get();

    const tokens = [];

    snapshot.forEach((doc) => {

        const token = doc.data().token;

        if (
            typeof token === "string" &&
            token.length > 0
        ) {
            tokens.push(token);
        }
    });

    return tokens;
}

// ==========================================
// RETRIEVE ADMIN DEVICE TOKENS
// ==========================================

async function getAdminTokens() {

    const snapshot = await db
        .collection("users")
        .where("role", "==", "admin")
        .get();

    const tokenLists = await Promise.all(
        snapshot.docs.map(
            (doc) => getUserTokens(doc.id)
        )
    );

    return [...new Set(tokenLists.flat())];
}

// ==========================================
// SEND TARGETED FCM NOTIFICATION
// ==========================================

async function sendNotification({
    tokens,
    title,
    body,
    type
}) {

    const uniqueTokens = [...new Set(tokens)];

    if (uniqueTokens.length === 0) {

        console.log(
            "[SKIPPED] No registered receiver devices:",
            type
        );

        return;
    }

    let successCount = 0;
    let failureCount = 0;

    // FCM supports up to 500 tokens per batch.

    for (
        let i = 0;
        i < uniqueTokens.length;
        i += 500
    ) {

        const batch = uniqueTokens.slice(
            i,
            i + 500
        );

        const response =
            await messaging.sendEachForMulticast({

                tokens: batch,

                notification: {
                    title: title,
                    body: body
                },

                data: {
                    type: type
                },

                android: {
                    priority: "high"
                },

                webpush: {
                    headers: {
                        Urgency: "high"
                    }
                }
            });

        successCount += response.successCount;

        failureCount += response.failureCount;

        response.responses.forEach((result) => {

            if (!result.success) {

                console.error(
                    "[FCM ERROR]",
                    result.error?.code || "Unknown error"
                );
            }
        });
    }

    console.log(
        "[FCM RESULT]",
        type,
        "| Successful:", successCount,
        "| Failed:", failureCount
    );
}

// ==========================================
// NEW RESERVATION NOTIFICATION
// ==========================================

async function notifyAdmins(reservationId, reservation) {

    if (
        reservation.status !== "pending" ||
        !["student", "faculty"].includes(
            reservation.requesterRole
        )
    ) {
        return;
    }

    // Ensure the request is still pending.

    const current = await db
        .collection("reservations")
        .doc(reservationId)
        .get();

    if (
        !current.exists ||
        current.data().status !== "pending"
    ) {
        return;
    }

    const tokens = await getAdminTokens();

    console.log(
        "[NEW RESERVATION]",
        reservationId
    );

    await sendNotification({

        tokens: tokens,

        title: "New Reservation Request",

        body:
            "A new classroom reservation request " +
            "is awaiting administrator review.",

        type: "reservation_request"
    });
}

// ==========================================
// APPROVAL OR REJECTION NOTIFICATION
// ==========================================

async function notifyRequester(
    reservationId,
    reservation
) {

    if (
        !["approved", "rejected"].includes(
            reservation.status
        )
    ) {
        return;
    }

    const uid = reservation.requestedBy;

    if (
        typeof uid !== "string" ||
        !uid ||
        uid.includes("/")
    ) {
        return;
    }

    const userSnapshot = await db
        .collection("users")
        .doc(uid)
        .get();

    if (!userSnapshot.exists) {
        return;
    }

    const user = userSnapshot.data();

    if (
        !["student", "faculty"].includes(user.role)
    ) {
        return;
    }

    const tokens = await getUserTokens(uid);

    const approved =
        reservation.status === "approved";

    console.log(
        "[RESERVATION DECISION]",
        reservationId,
        reservation.status
    );

    await sendNotification({

        tokens: tokens,

        title: approved
            ? "Reservation Approved"
            : "Reservation Rejected",

        body: approved
            ? "Your classroom reservation has been approved. " +
              "Open My Reservations for details."
            : "Your classroom reservation has been rejected. " +
              "Open My Reservations for details.",

        type: approved
            ? "reservation_approved"
            : "reservation_rejected"
    });
}

// ==========================================
// SERIAL NOTIFICATION QUEUE
// ==========================================

function enqueue(eventId, operation) {

    if (processedEvents.has(eventId)) {
        return;
    }

    processedEvents.add(eventId);

    notificationQueue = notificationQueue
        .then(operation)
        .catch((error) => {

            console.error(
                "[NOTIFICATION ERROR]",
                eventId,
                error.code || error.message
            );
        });
}

// ==========================================
// LISTEN FOR NEW RESERVATION REQUESTS
// ==========================================

const stopNewRequests = db
    .collection("reservations")
    .where("createdAt", ">=", startedAt)
    .onSnapshot(

        (snapshot) => {

            snapshot.docChanges().forEach((change) => {

                if (change.type !== "added") {
                    return;
                }

                const reservation = change.doc.data();

                enqueue(
                    `created_${change.doc.id}`,

                    () => notifyAdmins(
                        change.doc.id,
                        reservation
                    )
                );
            });
        },

        (error) => {

            console.error(
                "[REQUEST LISTENER ERROR]",
                error.code || error.message
            );
        }
    );

// ==========================================
// LISTEN FOR ADMINISTRATOR DECISIONS
// ==========================================

const stopDecisions = db
    .collection("reservations")
    .where("reviewedAt", ">=", startedAt)
    .onSnapshot(

        (snapshot) => {

            snapshot.docChanges().forEach((change) => {

                if (
                    change.type !== "added" &&
                    change.type !== "modified"
                ) {
                    return;
                }

                const reservation = change.doc.data();

                if (
                    !["approved", "rejected"].includes(
                        reservation.status
                    )
                ) {
                    return;
                }

                enqueue(
                    `decision_${change.doc.id}_${reservation.status}`,

                    () => notifyRequester(
                        change.doc.id,
                        reservation
                    )
                );
            });
        },

        (error) => {

            console.error(
                "[DECISION LISTENER ERROR]",
                error.code || error.message
            );
        }
    );

// ==========================================
// STARTUP MESSAGE
// ==========================================

console.log("======================================");

console.log("RoomRadar Reservation Notification Server");

console.log("Project:", projectId);

console.log("New Reservation Notifications: Enabled");

console.log("Approval Notifications: Enabled");

console.log("Rejection Notifications: Enabled");

console.log("======================================");

console.log("[READY] Reservation listener started.");

// ==========================================
// GRACEFUL SHUTDOWN
// ==========================================

async function shutdown() {

    console.log("Stopping notification listener...");

    stopNewRequests();

    stopDecisions();

    await notificationQueue;

    process.exit(0);
}

process.once("SIGINT", shutdown);

process.once("SIGTERM", shutdown);