const {
    initializeApp,
    applicationDefault
} = require("firebase-admin/app");

const {
    getFirestore
} = require("firebase-admin/firestore");

const {
    createHash
} = require("node:crypto");

// ==========================================
// FIREBASE INITIALIZATION
// ==========================================

const projectId =
    process.env.ROOMRADAR_PROJECT_ID ||
    "roomradar-48c41";

const app = initializeApp({
    credential: applicationDefault(),
    projectId: projectId
}, "roomradar-notification-history");

const db = getFirestore(app);

let queue = Promise.resolve();

// ==========================================
// GENERATE UNIQUE NOTIFICATION ID
// ==========================================

function notificationId(eventKey) {

    return createHash("sha256")
        .update(eventKey)
        .digest("hex");
}

function validTimestamp(value) {

    return value &&
        typeof value.toDate === "function";
}

function timestampKey(value) {

    return `${value.seconds}_${value.nanoseconds}`;
}

// ==========================================
// SAVE NOTIFICATION IN FIRESTORE
// ==========================================

async function saveNotification(uid, eventKey, data) {

    if (
        typeof uid !== "string" ||
        !uid ||
        uid.includes("/")
    ) {
        return;
    }

    if (!validTimestamp(data.createdAt)) {
        return;
    }

    const id = notificationId(eventKey);

    const reference = db
        .collection("users")
        .doc(uid)
        .collection("notifications")
        .doc(id);

    try {

        // Create only. Never overwrite existing read
        // status or restore deleted notifications.

        await reference.create({

            title: data.title,

            body: data.body,

            type: data.type,

            category: data.category,

            referenceId: data.referenceId,

            isRead: false,

            deleted: false,

            createdAt: data.createdAt
        });

        console.log(
            "[HISTORY SAVED]",
            data.type
        );

    } catch (error) {

        // Firestore ALREADY_EXISTS means this event
        // has already been stored.

        if (
            error.code === 6 ||
            error.code === "already-exists"
        ) {
            return;
        }

        throw error;
    }
}

// ==========================================
// FIND USERS BY ROLE
// ==========================================

async function getUsersByRole(role) {

    const snapshot = await db
        .collection("users")
        .where("role", "==", role)
        .get();

    return snapshot.docs.map(
        document => document.id
    );
}

async function getUserRole(uid) {

    if (
        typeof uid !== "string" ||
        !uid ||
        uid.includes("/")
    ) {
        return null;
    }

    const snapshot = await db
        .collection("users")
        .doc(uid)
        .get();

    return snapshot.exists
        ? snapshot.data().role
        : null;
}

// ==========================================
// SAVE FOR MULTIPLE RECIPIENTS
// ==========================================

async function saveForUsers(
    recipients,
    eventKey,
    data
) {

    const uniqueRecipients = [
        ...new Set(recipients)
    ];

    // Process recipients in small groups.

    for (
        let i = 0;
        i < uniqueRecipients.length;
        i += 20
    ) {

        const batch = uniqueRecipients.slice(
            i,
            i + 20
        );

        await Promise.all(
            batch.map(uid =>
                saveNotification(
                    uid,
                    eventKey,
                    data
                )
            )
        );
    }
}

// ==========================================
// RESERVATION NOTIFICATION HISTORY
// ==========================================

async function processReservation(document) {

    const reservation = document.data();

    const id = document.id;

    if (
        !["student", "faculty"].includes(
            reservation.requesterRole
        )
    ) {
        return;
    }

    // ======================================
    // NEW REQUEST: ADMIN NOTIFICATION
    // ======================================

    if (validTimestamp(reservation.createdAt)) {

        const admins =
            await getUsersByRole("admin");

        await saveForUsers(

            admins,

            `reservation_created_${id}`,

            {
                title: "New Reservation Request",

                body:
                    "A classroom reservation was submitted. " +
                    "Open Room Reservations to view its status.",

                type: "reservation_request",

                category: "reservation",

                referenceId: id,

                createdAt: reservation.createdAt
            }
        );
    }

    // ======================================
    // APPROVAL OR REJECTION: REQUESTER
    // ======================================

    if (
        !["approved", "rejected"].includes(
            reservation.status
        ) ||
        !validTimestamp(reservation.reviewedAt)
    ) {
        return;
    }

    const uid = reservation.requestedBy;

    const role = await getUserRole(uid);

    if (
        !["student", "faculty"].includes(role)
    ) {
        return;
    }

    const approved =
        reservation.status === "approved";

    await saveNotification(

        uid,

        `reservation_${reservation.status}_${id}`,

        {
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
                : "reservation_rejected",

            category: "reservation",

            referenceId: id,

            createdAt: reservation.reviewedAt
        }
    );
}

// ==========================================
// ACADEMIC NOTIFICATION TITLES
// ==========================================

const academicTitles = {

    assignment: "Assignment",

    announcement: "Announcement",

    class_schedule: "Class Schedule",

    exam: "Exam Schedule",

    attendance: "Attendance",

    result: "Result"
};

// ==========================================
// ACADEMIC NOTIFICATION HISTORY
// ==========================================

async function processAcademicUpdate(document) {

    const record = document.data();

    const id = document.id;

    const label = academicTitles[record.type];

    if (!label) return;

    const isPrivate = [
        "attendance",
        "result"
    ].includes(record.type);

    const createdAt =
        record.updatedAt || record.createdAt;

    if (!validTimestamp(createdAt)) {
        return;
    }

    let recipients = [];

    // ======================================
    // PRIVATE ACADEMIC RECORD
    // ======================================

    if (isPrivate) {

        if (record.audience === "all") {
            return;
        }

        const role = await getUserRole(
            record.audience
        );

        if (role !== "student") {
            return;
        }

        recipients = [record.audience];

    } else {

        // Public academic records.

        if (record.audience !== "all") {
            return;
        }

        recipients =
            await getUsersByRole("student");
    }

    // Detect an updated academic record.

    const updated =
        validTimestamp(record.createdAt) &&
        timestampKey(createdAt) !==
            timestampKey(record.createdAt);

    const title = isPrivate
        ? `${label} Updated`
        : updated
            ? `${label} Updated`
            : `New ${label}`;

    // Avoid storing private attendance and result
    // values inside notification previews.

    const body = isPrivate

        ? `Your ${label.toLowerCase()} record ` +
          "is available in Academics."

        : (
            typeof record.title === "string"
                ? record.title.slice(0, 200)
                : "A new academic update is available."
        );

    await saveForUsers(

        recipients,

        `academic_${id}_${timestampKey(createdAt)}`,

        {
            title: title,

            body: body,

            type: record.type,

            category: "academic",

            referenceId: id,

            createdAt: createdAt
        }
    );
}

// ==========================================
// RETRY FAILED HISTORY OPERATIONS
// ==========================================

async function withRetry(operation) {

    for (
        let attempt = 1;
        attempt <= 3;
        attempt++
    ) {

        try {

            await operation();

            return;

        } catch (error) {

            if (attempt === 3) {
                throw error;
            }

            await new Promise(resolve =>
                setTimeout(resolve, attempt * 1000)
            );
        }
    }
}

// ==========================================
// PROCESS FIRESTORE CHANGES
// ==========================================

function enqueueChanges(snapshot, handler) {

    const documents = snapshot.docChanges()

        .filter(change =>
            change.type !== "removed"
        )

        .map(change => change.doc);

    queue = queue.then(async () => {

        for (const document of documents) {

            try {

                await withRetry(
                    () => handler(document)
                );

            } catch (error) {

                console.error(
                    "[HISTORY ERROR]",
                    document.id,
                    error.code || error.message
                );
            }
        }

    }).catch(error => {

        console.error(
            "[HISTORY QUEUE ERROR]",
            error.code || error.message
        );
    });
}

// ==========================================
// RESERVATION HISTORY LISTENER
// ==========================================

const stopReservations = db
    .collection("reservations")
    .onSnapshot(

        snapshot => {

            enqueueChanges(
                snapshot,
                processReservation
            );
        },

        error => {

            console.error(
                "[RESERVATION HISTORY ERROR]",
                error.code || error.message
            );
        }
    );

// ==========================================
// ACADEMIC HISTORY LISTENER
// ==========================================

const stopAcademics = db
    .collection("academic_updates")
    .onSnapshot(

        snapshot => {

            enqueueChanges(
                snapshot,
                processAcademicUpdate
            );
        },

        error => {

            console.error(
                "[ACADEMIC HISTORY ERROR]",
                error.code || error.message
            );
        }
    );

// ==========================================
// STARTUP MESSAGE
// ==========================================

console.log("======================================");

console.log("RoomRadar Notification History");

console.log("Project:", projectId);

console.log("Reservation History: Enabled");

console.log("Academic History: Enabled");

console.log("Duplicate Protection: Enabled");

console.log("======================================");

console.log("[READY] Notification history listener started.");

// Optional cleanup when used by another backend.

module.exports.stopHistory = async function () {

    stopReservations();

    stopAcademics();

    await queue;
};