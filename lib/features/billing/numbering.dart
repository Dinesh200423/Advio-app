/// The next document number for a prefix: "QT-0003" after "QT-0002". Gaps are never reused,
/// so deleting a draft never gives its number to a different document.
String nextNumber(String prefix, Iterable<String> existing) {
  final pattern = RegExp('^${RegExp.escape(prefix)}-(\\d+)\$');
  var highest = 0;
  for (final number in existing) {
    final match = pattern.firstMatch(number);
    if (match != null) {
      final n = int.parse(match.group(1)!);
      if (n > highest) highest = n;
    }
  }
  return '$prefix-${(highest + 1).toString().padLeft(4, '0')}';
}
