/// Reads comma, semicolon or tab separated text (what Excel and Google Sheets save as CSV).
/// Handles quoted cells that contain the separator, quotes ("" is one quote) and line breaks.
List<List<String>> parseCsv(String text) {
  var src = text.startsWith('\uFEFF') ? text.substring(1) : text;
  src = src.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final delimiter = _detectDelimiter(src);

  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;

  void endCell() {
    row.add(cell.toString().trim());
    cell.clear();
  }

  void endRow() {
    endCell();
    if (row.any((c) => c.isNotEmpty)) rows.add(row); // blank lines are skipped
    row = <String>[];
  }

  for (var i = 0; i < src.length; i++) {
    final ch = src[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < src.length && src[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"' && cell.isEmpty) {
      inQuotes = true;
    } else if (ch == delimiter) {
      endCell();
    } else if (ch == '\n') {
      endRow();
    } else {
      cell.write(ch);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}

/// Looks at the first line (outside quotes) and picks whichever separator it uses most.
String _detectDelimiter(String src) {
  final counts = {',': 0, ';': 0, '\t': 0};
  var inQuotes = false;
  for (var i = 0; i < src.length; i++) {
    final ch = src[i];
    if (ch == '"') inQuotes = !inQuotes;
    if (!inQuotes) {
      if (ch == '\n') break;
      if (counts.containsKey(ch)) counts[ch] = counts[ch]! + 1;
    }
  }
  final best = counts.entries.reduce((a, b) => b.value > a.value ? b : a);
  return best.value == 0 ? ',' : best.key;
}
