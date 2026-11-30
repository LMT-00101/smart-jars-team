/// Text normalization for search (same rules as the backend): lower case,
/// Vietnamese diacritics removed (`đ` → `d`), whitespace collapsed.
/// "Chuyển  TIỀN" and "chuyen tien" both become "chuyen tien".
library;

const Map<String, String> _groups = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};

final Map<String, String> _plain = {
  for (final entry in _groups.entries)
    for (final char in entry.value.split('')) char: entry.key,
};

String normalizeSearch(String text) {
  final buffer = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    buffer.write(_plain[char] ?? char);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Whether [text] contains [query] once both are normalized.
bool searchMatches(String text, String query) =>
    normalizeSearch(text).contains(normalizeSearch(query));
