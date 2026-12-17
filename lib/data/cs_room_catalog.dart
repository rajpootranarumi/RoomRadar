class CsRoomCatalog {
  static const String semester = 'Fall 2026';

  static const Map<String, int?> rooms = {
    // A rooms
    'A1.1': 63,
    'A1.2': 63,
    'A1.3': 63,
    'A2.1': 63,
    'A2.2': 63,
    'A3': 63,

    // B rooms
    'B1': 100,
    'B2': 40,
    'B4': 40,
    'B5': 70,
    'B6': 40,
    'B10': 70,
    'B11': 70,
    'B12': 100,

    // C rooms
    'C1': 77,
    'C1.1': 77,
    'C1.2': 48,
    'C1.3': 77,
    'C1.4': 77,
    'C1.5': 35,
    'C1.6': 35,
    'C2.2': 48,
    'C2.3': 48,
    'C2.4': 77,
    'C2.5': 77,
    'C3': 36,
    'C4': 77,
    'C5': 77,

    // D rooms
    'D1': 72,
    'D2': 63,
    'D3': 63,
    'D4': 66,
    'D6': 72,
    'D7': 72,
    'D8': 72,
    'D9': 72,

    // W rooms
    'W1': 73,
    'W2': 81,
    'W3': 73,
    'W4': 81,

    // Computer laboratories
    'CLab-1': 45,
    'CLab-2': 45,
    'CLab-3': 45,
    'CLab-4': 45,
    'CLab-5': 45,
    'CLab-6': 45,
    'CLab-7': 45,
    'CLab-8': 45,
    'CLab-9': 45,
    'CLab-10': 45,
    'CLab-11': 45,
    'CLab-12': 45,

    // Other rooms and laboratories
    'DLD Lab': 40,
    'Networking Lab': null,
    'Physics Lab': 70,
    'HEC Smart Class Room': 30,
    'Seminar Room (D Block)': 100,
  };

  static String roomType(String name) {
    if (name.startsWith('CLab-') || name == 'Networking Lab') {
      return 'Computer Lab';
    }

    if (name.endsWith('Lab')) {
      return 'Other';
    }

    if (name.startsWith('Seminar Room')) {
      return 'Seminar Room';
    }

    return 'Lecture Room';
  }
}
