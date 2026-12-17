"use strict";

const {
    initializeApp,
    applicationDefault
} = require("firebase-admin/app");

const {
    getFirestore
} = require("firebase-admin/firestore");

const {
    getMessaging
} = require("firebase-admin/messaging");

// ==========================================
// INITIALIZE FIREBASE ADMIN
// ==========================================

const projectId = process.env.ROOMRADAR_PROJECT_ID;

if (!projectId) {
    throw new Error(
        "Set ROOMRADAR_PROJECT_ID before starting."
    );
}

const app = initializeApp({
    credential: applicationDefault(),
    projectId: projectId
});

const db = getFirestore(app);

const messaging = getMessaging(app);

console.log("====================================");
console.log("RoomRadar Notification Server");
console.log("Project:", projectId);
console.log("====================================");

// ==========================================
// NOTIFICATION TYPES
// ==========================================

const notificationTitles = {
    assignment: "New Assignment",
    announcement: "New Announcement",
    class_schedule: "New Class Schedule",
    exam: "New Exam Schedule",
    attendance: "Academic Record Updated",
    result: "Result Published"
};

const privateTypes = new Set([
    "attendance",
    "result"
]);

const publicTypes = new Set([
    "assignment",
    "announcement",
    "class_schedule",
    "exam"
]);

// ==========================================
// DETECT ACADEMIC EVENT
// ==========================================

function getNotificationTitle(before, after) {

    // Newly created record
    if (!before) {
        return notificationTitles[after.type];
    }

    const dateChanged =
        !before.eventAt?.isEqual(after.eventAt);

    // Class timing changed
    if (
        after.type === "class_schedule"
        && dateChanged
    ) {
        return "Class Timing Changed";
    }

    // Assignment deadline changed
    if (
        after.type === "assignment"
        && dateChanged
    ) {
        return "Assignment Deadline Changed";
    }

    // Exam schedule changed
    if (
        after.type === "exam"
        && dateChanged
    ) {
        return "Exam Schedule Changed";
    }

    // Announcement updated
    if (
        after.type === "announcement"
        && (
            before.title !== after.title
            || before.details !== after.details
        )
    ) {
        return "Announcement Updated";
    }

    // Attendance or result updated
    if (
        privateTypes.has(after.type)
        && (
            before.title !== after.title
            || before.details !== after.details
            || dateChanged
        )
    ) {
        return after.type === "result"
            ? "Result Updated"
            : "Academic Record Updated";
    }

    return null;
}

// ==========================================
// GET RECIPIENT DEVICE TOKENS
// ==========================================

async function getRecipients(record) {

    let users;

    // Public campus updates
    if (
        record.audience === "all"
        && publicTypes.has(record.type)
    ) {
        const snapshot = await db
            .collection("users")
            .where("role", "==", "student")
            .get();

        users = snapshot.docs;
    }

    // Private attendance and results
    else if (
        privateTypes.has(record.type)
        && typeof record.audience === "string"
        && record.audience !== "all"
        && !record.audience.includes("/")
    ) {
        const student = await db
            .collection("users")
            .doc(record.audience)
            .get();

        users =
            student.exists
            && student.data().role === "student"
                ? [student]
                : [];
    }

    else {
        return new Map();
    }

    // Store unique tokens and their references
    const recipients = new Map();

    // Process users in small groups
    for (let i = 0; i < users.length; i += 20) {

        const group = users.slice(i, i + 20);

        const snapshots = await Promise.all(
            group.map(user =>
                user.ref
                    .collection("devices")
                    .get()
            )
        );

        for (const snapshot of snapshots) {

            for (const document of snapshot.docs) {

                const token = document.data().token;

                if (
                    typeof token !== "string"
                    || !token
                ) {
                    continue;
                }

                if (!recipients.has(token)) {
                    recipients.set(token, []);
                }

                recipients
                    .get(token)
                    .push(document.ref);
            }
        }
    }

    return recipients;
}

// ==========================================
// SEND AUTOMATIC PUSH NOTIFICATIONS
// ==========================================

async function sendNotification(title, record) {

    const recipients = await getRecipients(record);

    const tokens = [...recipients.keys()];

    if (tokens.length === 0) {

        console.log(
            "[FCM] No registered student devices"
        );

        return;
    }

    console.log(
        "[FCM] Sending:",
        title
    );

    console.log(
        "[FCM] Recipient devices:",
        tokens.length
    );

    let successCount = 0;

    let failureCount = 0;

    // FCM multicast supports up to 500 tokens
    for (let i = 0; i < tokens.length; i += 500) {

        const batch = tokens.slice(i, i + 500);

        const response =
            await messaging.sendEachForMulticast({

                tokens: batch,

                notification: {
                    title: `RoomRadar: ${title}`,

                    body:
                        "Open RoomRadar to view "
                        + "your academic updates."
                },

                android: {
                    priority: "high"
                }
            });

        successCount += response.successCount;

        failureCount += response.failureCount;

        // Remove permanently invalid device tokens
        for (
            let j = 0;
            j < response.responses.length;
            j++
        ) {

            const result = response.responses[j];

            if (result.success) {
                continue;
            }

            const code = result.error?.code;

            console.log(
                "[FCM] Delivery error:",
                code
            );

            if (
                code ===
                    "messaging/registration-token-not-registered"

                ||

                code ===
                    "messaging/invalid-registration-token"
            ) {
                const references =
                    recipients.get(batch[j]);

                await Promise.allSettled(
                    references.map(
                        reference =>
                            reference.delete()
                    )
                );
            }
        }
    }

    console.log(
        `[FCM] ${title}: `
        + `sent=${successCount}, `
        + `failed=${failureCount}`
    );
}

// ==========================================
// REAL-TIME FIRESTORE LISTENER
// ==========================================

let initialized = false;

// Previous document states
const previousRecords = new Map();

// Process notifications sequentially
let notificationQueue = Promise.resolve();

const unsubscribe = db
    .collection("academic_updates")
    .onSnapshot(

        snapshot => {

            // Do not resend all old notifications
            // when the server first starts.
            if (!initialized) {

                snapshot.docs.forEach(document => {

                    previousRecords.set(
                        document.id,
                        document.data()
                    );

                });

                initialized = true;

                console.log(
                    "[READY] RoomRadar FCM "
                    + "backend listening."
                );

                console.log(
                    "Publish a new academic record now."
                );

                return;
            }

            for (const change of snapshot.docChanges()) {

                const id = change.doc.id;

                const before =
                    previousRecords.get(id);

                // Ignore deleted records
                if (change.type === "removed") {

                    previousRecords.delete(id);

                    continue;
                }

                const after = change.doc.data();

                previousRecords.set(id, after);

                const title =
                    getNotificationTitle(
                        before,
                        after
                    );

                if (!title) {
                    continue;
                }

                notificationQueue =
                    notificationQueue
                        .then(() =>
                            sendNotification(
                                title,
                                after
                            )
                        )
                        .catch(error => {

                            console.error(
                                "[FCM] Send failed:",
                                error.message
                            );

                        });
            }
        },

        error => {

            console.error(
                "[FIRESTORE] Listener failed:",
                error.message
            );

            process.exitCode = 1;
        }
    );

// ==========================================
// STOP SERVER SAFELY
// ==========================================

process.on("SIGINT", () => {

    console.log(
        "Stopping RoomRadar notification server..."
    );

    unsubscribe();

    process.exit(0);
});