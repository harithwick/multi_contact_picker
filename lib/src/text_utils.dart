import 'package:characters/characters.dart';

const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a',
  'ą': 'a', 'ă': 'a', //
  'æ': 'ae', 'ç': 'c', 'ć': 'c', 'č': 'c', 'ď': 'd', 'đ': 'd', 'ð': 'd',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ę': 'e', 'ě': 'e',
  'ė': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i', 'į': 'i', 'ı': 'i',
  'ł': 'l', 'ľ': 'l', 'ñ': 'n', 'ń': 'n', 'ň': 'n',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o',
  'ő': 'o', 'œ': 'oe',
  'ř': 'r', 'ś': 's', 'š': 's', 'ş': 's', 'ș': 's', 'ß': 'ss', 'ť': 't',
  'ț': 't', 'þ': 'th',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ů': 'u', 'ű': 'u',
  'ų': 'u',
  'ý': 'y', 'ÿ': 'y', 'ź': 'z', 'ż': 'z', 'ž': 'z',
};

/// Lower-cases [input] and strips common Latin accents, for search and sorting.
String normalize(String input) {
  final lower = input.toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_accents[char] ?? char);
  }
  return buffer.toString();
}

/// Keeps only the digits of [input].
String digitsOf(String input) => input.replaceAll(RegExp(r'[^0-9]'), '');

final _letter = RegExp(r'\p{L}', unicode: true);

const _hangulInitials = [
  'ㄱ', 'ㄱ', 'ㄴ', 'ㄷ', 'ㄷ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅂ', 'ㅅ', //
  'ㅅ', 'ㅇ', 'ㅈ', 'ㅈ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
];

/// The index letter a name is filed under when the platform gives none.
///
/// Latin names go under A-Z with accents removed. Other alphabets, such as
/// Cyrillic and Greek, go under their own capital letter, and Korean under
/// its first consonant. Chinese and Japanese characters, digits and symbols
/// go under `#`, because their index letter depends on the reading, which
/// only the phone knows.
String sectionOf(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '#';
  final n = normalize(trimmed);
  final first = n.characters.first.toUpperCase();
  final code = first.runes.first;
  if (code >= 65 && code <= 90) return first;
  if (code >= 0xAC00 && code <= 0xD7A3) {
    return _hangulInitials[(code - 0xAC00) ~/ 588];
  }
  if (_isCjk(first) || !_letter.hasMatch(first)) return '#';
  return first;
}

/// Orders index letters: A-Z, then other alphabets by code point, then `#`.
int compareSections(String a, String b) {
  int group(String s) {
    if (s == '#') return 2;
    final c = s.runes.first;
    return c >= 65 && c <= 90 ? 0 : 1;
  }

  final byGroup = group(a) - group(b);
  return byGroup != 0 ? byGroup : a.compareTo(b);
}

const _honorifics = {
  'mr',
  'mrs',
  'ms',
  'miss',
  'mx',
  'dr',
  'prof',
  'sir',
  'dame',
  'rev',
  'fr',
  'hon',
  'capt',
  'lt',
  'col',
  'gen',
  'sr',
  'sra',
  'herr',
  'frau',
  'mme',
  'mlle',
};

bool _isHonorific(String word) =>
    _honorifics.contains(normalize(word).replaceAll('.', ''));

/// [name] without leading honorifics, so "Dr. Kate Bell" sorts under K.
String withoutHonorifics(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  var i = 0;
  while (i < words.length - 1 && _isHonorific(words[i])) {
    i++;
  }
  return words.sublist(i).join(' ');
}

/// Whether [char] is a CJK ideograph, kana or hangul syllable.
bool _isCjk(String char) {
  final c = char.runes.first;
  return (c >= 0x3040 && c <= 0x30FF) || // kana
      (c >= 0x3400 && c <= 0x4DBF) ||
      (c >= 0x4E00 && c <= 0x9FFF) ||
      (c >= 0xAC00 && c <= 0xD7AF) || // hangul
      (c >= 0xF900 && c <= 0xFAFF) ||
      (c >= 0x20000 && c <= 0x2FA1F);
}

/// Initials from the first and last word of [name], such as "AB" for
/// "Anna-Karin Elisabeth Bergström". Leading honorifics ("Dr.") are skipped,
/// and CJK names give one character. Safe with extra spaces, empty input and
/// emoji.
String initialsOf(String name) {
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  while (words.length > 1 && _isHonorific(words.first)) {
    words.removeAt(0);
  }
  if (words.isEmpty) return '';
  String first(String w) => w.characters.first.toUpperCase();
  final start = first(words.first);
  if (_isCjk(start)) return start;
  if (words.length == 1) return start;
  return start + first(words.last);
}
