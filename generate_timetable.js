const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const crypto = require("crypto");

const payload = `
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
`;

// ==========================================
// DECOMPRESS AND VERIFY TIMETABLE DATA
// ==========================================

const compressed = Buffer.from(
    payload.replace(/\s/g, ""),
    "base64"
);

const raw = zlib.brotliDecompressSync(compressed);

const checksum = crypto
    .createHash("sha256")
    .update(raw)
    .digest("hex");

const expectedChecksum =
    "4ab8952180cf6b8fa11c5126ab28db42cfcf713686cee10beee8f5a7c6196f4f";

if (checksum !== expectedChecksum) {
    throw new Error("Timetable data verification failed.");
}

const packed = JSON.parse(raw.toString("utf8"));

const alphabet =
    "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_";

function decode(character) {
    const value = alphabet.indexOf(character);

    if (value === -1) {
        throw new Error("Invalid timetable character.");
    }

    return value;
}

// ==========================================
// RECONSTRUCT CLASSROOMS
// ==========================================

const rooms = packed.rooms.map(room => ({
    id: room[0],
    capacity: room[1],
    type: room[2],
    floor: null,
    equipment: []
}));

// ==========================================
// RECONSTRUCT LECTURE ENTRIES
// ==========================================

const events = [];

if (packed.rows.length % 10 !== 0) {
    throw new Error("Invalid lecture data.");
}

for (let i = 0; i < packed.rows.length; i += 10) {

    const row = packed.rows.slice(i, i + 10);

    const indexes = [
        decode(row[0]),
        decode(row[1]),
        decode(row[2]) * 64 + decode(row[3]),
        decode(row[4]) * 64 + decode(row[5]),
        decode(row[6]),
        decode(row[7]),
        decode(row[8]),
        decode(row[9])
    ];

    const event = {};

    packed.keys.forEach((key, index) => {
        event[key] = packed.dicts[index][indexes[index]];
    });

    events.push(event);
}

// ==========================================
// CREATE COMPLETE TIMETABLE
// ==========================================

const timetable = {
    semester: packed.semester,
    source: packed.source,
    rooms: rooms,
    events: events
};

const finalChecksum = crypto
    .createHash("sha256")
    .update(JSON.stringify(timetable))
    .digest("hex");

if (
    finalChecksum !==
    "ae95114ce868905d1288600ebbb29c39b250c0fb570a2122ef5c04e3bc61e8ef"
) {
    throw new Error("Final timetable verification failed.");
}

if (rooms.length !== 57 || events.length !== 559) {
    throw new Error("Unexpected timetable record count.");
}

// ==========================================
// SAVE JSON FILE
// ==========================================

const outputDirectory = path.join(
    __dirname,
    "assets",
    "data"
);

fs.mkdirSync(outputDirectory, {
    recursive: true
});

const outputPath = path.join(
    outputDirectory,
    "timetable.json"
);

fs.writeFileSync(
    outputPath,
    JSON.stringify(timetable, null, 2),
    {
        encoding: "utf8",
        flag: "wx"
    }
);

// ==========================================
// DISPLAY RESULTS
// ==========================================

console.log("====================================");
console.log("RoomRadar Timetable Generated");
console.log("====================================");
console.log("Semester:", timetable.semester);
console.log("Total Classrooms:", rooms.length);
console.log("Total Lectures:", events.length);

const sections = new Set(
    events.map(event => event.section)
);

console.log("Total Sections:", sections.size);

const weekdays = [
    "Monday",
    "Tuesday",
    "Wednesday",
    "Thursday",
    "Friday"
];

weekdays.forEach(day => {
    const count = events.filter(
        event => event.day === day
    ).length;

    console.log(day + ":", count);
});

console.log("Data verification: PASSED");
console.log("File saved:", outputPath);
console.log("====================================");