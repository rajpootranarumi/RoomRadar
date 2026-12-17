import re
import fitz

DAYS = [
    "Monday",
    "Tuesday",
    "Wednesday",
    "Thursday",
    "Friday"
]

TIME = re.compile(
    r"(\d{1,2}):(\d{2})\s*[-–]\s*(\d{1,2}):(\d{2})"
)

SECTION = re.compile(
    r"^([A-Z]{2}\d{2}-[A-Z0-9]+-\d+-[A-Z0-9]+)\s*\(\d+\)$"
)

ROOM = re.compile(
    r"^([A-Za-z0-9][A-Za-z0-9. ()-]{0,79}?)(?:\s*\((\d+)\))?$"
)


def clean(text):
    return " ".join(text.split())


# Convert timetable times into minutes after midnight.

def interval(match, previous=0):

    a, b, c, d = map(int, match.groups())

    if not (
        1 <= a <= 12
        and 1 <= c <= 12
        and 0 <= b < 60
        and 0 <= d < 60
    ):
        raise ValueError("Unsupported clock format")

    start = (a % 12) * 60 + b

    if a == 12:
        start = 720 + b

    while start < previous:
        start += 720

    end = (c % 12) * 60 + d

    if c == 12:
        end = 720 + d

    while end <= start:
        end += 720

    if end > 1440:
        raise ValueError("Invalid timetable time")

    return start, end


# Extract timetable information from PDF.

def parse_pdf(raw, source):

    rooms = {}
    events = []
    warnings = []

    day = None
    semester = None

    with fitz.open(
        stream=raw,
        filetype="pdf"
    ) as document:

        if not 1 <= len(document) <= 100:
            raise ValueError(
                "PDF must contain 1-100 pages"
            )

        for index, page in enumerate(document, 1):

            lines = page.get_text().splitlines()

            found_days = [
                item for item in DAYS
                if item in lines
            ]

            if len(found_days) == 1:
                day = found_days[0]

            # Detect semester dynamically.

            match = re.search(
                r"\bTimetable\s+([A-Z]{2}\d{2})\b",
                "\n".join(lines)
            )

            if match:

                if semester and semester != match[1]:
                    raise ValueError("Mixed semesters")

                semester = match[1]

            if not day or not semester:
                raise ValueError(
                    f"Page {index}: missing day or semester"
                )

            # Detect timetable tables.

            tables = page.find_tables().tables

            if len(tables) != 1:
                raise ValueError(
                    f"Page {index}: unsupported table layout"
                )

            table = tables[0]

            rows = table.extract()

            # Detect lecture time headers.

            headers = [
                i for i, row in enumerate(rows)
                if sum(
                    bool(TIME.search(value or ""))
                    for value in row
                ) >= 2
            ]

            if len(headers) != 1:
                raise ValueError(
                    f"Page {index}: invalid time header"
                )

            header = headers[0]

            slots = []

            previous = 360

            for column, value in enumerate(rows[header]):

                match = TIME.search(value or "")

                if not match:
                    continue

                start, end = interval(match, previous)

                previous = end

                box = table.rows[header].cells[column]

                if box is None:
                    raise ValueError(
                        f"Page {index}: missing time cell"
                    )

                slots.append((
                    column,
                    box,
                    start,
                    end,
                    "break" in value.lower()
                ))

            breaks = [
                slot for slot in slots
                if slot[4]
            ]

            # Extract student sections and lectures.

            for row_index in range(
                header + 1,
                len(rows)
            ):

                row = rows[row_index]

                section_match = SECTION.fullmatch(
                    clean(row[0] or "")
                )

                if not section_match:
                    raise ValueError(
                        f"Page {index}: invalid section {row[0]}"
                    )

                section = section_match[1]

                for column, _, _, _, is_break in slots:

                    value = row[column]

                    if is_break or not (value or "").strip():
                        continue

                    box = table.rows[row_index].cells[column]

                    if box is None:
                        raise ValueError(
                            f"Page {index}: missing lecture cell"
                        )

                    blocks = page.get_text(
                        "blocks",
                        clip=fitz.Rect(box)
                    )

                    if len(blocks) < 3:
                        raise ValueError(
                            f"Page {index}: incomplete lecture {value}"
                        )

                    subject = clean(blocks[0][4])

                    teacher = clean(
                        " ".join(
                            block[4]
                            for block in blocks[1:-1]
                        )
                    )

                    room_match = ROOM.fullmatch(
                        clean(blocks[-1][4])
                    )

                    if not room_match:
                        raise ValueError(
                            f"Page {index}: invalid classroom"
                        )

                    room_name = room_match[1].strip()

                    # Extract seating capacity.

                    capacity = (
                        int(room_match[2])
                        if room_match[2]
                        else None
                    )

                    if capacity is not None and not (
                        1 <= capacity <= 1000
                    ):
                        raise ValueError(
                            "Invalid classroom capacity"
                        )

                    if (
                        room_name in rooms
                        and rooms[room_name]["capacity"]
                        not in (None, capacity)
                        and capacity is not None
                    ):
                        raise ValueError(
                            f"Conflicting capacity: {room_name}"
                        )

                    if (
                        room_name not in rooms
                        or rooms[room_name]["capacity"] is None
                    ):
                        rooms[room_name] = {
                            "id": room_name,
                            "capacity": capacity
                        }

                    # Detect merged cells for longer lectures.

                    covered = [
                        slot for slot in slots
                        if not slot[4]
                        and box[0] <= (
                            slot[1][0] + slot[1][2]
                        ) / 2 <= box[2]
                    ]

                    if not covered:
                        raise ValueError(
                            f"Page {index}: cannot determine timing"
                        )

                    start = covered[0][2]

                    end = covered[-1][3]

                    # Handle special lecture timings.

                    if len(covered) == 1 and (
                        "2 hr" in subject.lower()
                        or "quran" in subject.lower()
                    ):

                        adjacent = next(
                            (
                                slot for slot in breaks
                                if slot[2] == end
                            ),
                            None
                        )

                        note = (
                            TIME.search(
                                row[adjacent[0]] or ""
                            )
                            if adjacent
                            else None
                        )

                        if adjacent and not note:

                            note = TIME.search(
                                rows[header + 1][adjacent[0]]
                                or ""
                            )

                        if note:

                            note_start, note_end = interval(
                                note,
                                start
                            )

                            if (
                                note_start == start
                                and end <= note_end <= adjacent[3]
                            ):
                                end = note_end

                            else:
                                warnings.append(
                                    f"Page {index}: check timing "
                                    f"for {section} {subject}"
                                )

                        elif "2 hr" in subject.lower():

                            warnings.append(
                                f"Page {index}: check 2 hr timing "
                                f"for {section} {subject}"
                            )

                    events.append({
                        "day": day,
                        "section": section,
                        "subject": subject,
                        "teacher": teacher,
                        "room": room_name,
                        "start": start,
                        "end": end,
                        "page": index
                    })

    if set(
        event["day"] for event in events
    ) != set(DAYS):

        raise ValueError(
            "All five weekdays must contain lectures"
        )

    return {
        "semester": semester,
        "source": source,
        "rooms": list(rooms.values()),
        "events": events,
        "warnings": warnings
    }