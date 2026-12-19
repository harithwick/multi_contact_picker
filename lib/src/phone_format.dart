/// Puts phone numbers in E.164, the standard international form such as
/// `+61412345678`.
library;

/// Country calling codes by ISO 3166 region.
const Map<String, String> _callingCodes = {
  // North America and the Caribbean share +1.
  'US': '1', 'CA': '1', 'PR': '1', 'DO': '1', 'JM': '1', 'TT': '1',
  'BS': '1', 'BB': '1', 'AG': '1', 'BM': '1', 'GU': '1', 'VI': '1',
  'KY': '1', 'LC': '1', 'GD': '1', 'VC': '1', 'KN': '1', 'DM': '1',
  'AS': '1', 'MP': '1', 'SX': '1', 'TC': '1', 'VG': '1', 'AI': '1',
  'MS': '1',
  'RU': '7', 'KZ': '7',
  'EG': '20', 'ZA': '27', 'GR': '30', 'NL': '31', 'BE': '32', 'FR': '33',
  'ES': '34', 'HU': '36', 'IT': '39', 'VA': '39', 'RO': '40', 'CH': '41',
  'AT': '43', 'GB': '44', 'GG': '44', 'IM': '44', 'JE': '44', 'DK': '45',
  'SE': '46', 'NO': '47', 'PL': '48', 'DE': '49', 'PE': '51', 'MX': '52',
  'CU': '53', 'AR': '54', 'BR': '55', 'CL': '56', 'CO': '57', 'VE': '58',
  'MY': '60', 'AU': '61', 'ID': '62', 'PH': '63', 'NZ': '64', 'SG': '65',
  'TH': '66', 'JP': '81', 'KR': '82', 'VN': '84', 'CN': '86', 'TR': '90',
  'IN': '91', 'PK': '92', 'AF': '93', 'LK': '94', 'MM': '95', 'IR': '98',
  'MA': '212', 'DZ': '213', 'TN': '216', 'LY': '218', 'GM': '220',
  'SN': '221', 'ML': '223', 'GN': '224', 'CI': '225', 'BF': '226',
  'NE': '227', 'TG': '228', 'BJ': '229', 'MU': '230', 'LR': '231',
  'SL': '232', 'GH': '233', 'NG': '234', 'TD': '235', 'CF': '236',
  'CM': '237', 'CV': '238', 'GA': '241', 'CG': '242', 'CD': '243',
  'AO': '244', 'SC': '248', 'SD': '249', 'RW': '250', 'ET': '251',
  'SO': '252', 'DJ': '253', 'KE': '254', 'TZ': '255', 'UG': '256',
  'BI': '257', 'MZ': '258', 'ZM': '260', 'MG': '261', 'RE': '262',
  'ZW': '263', 'NA': '264', 'MW': '265', 'LS': '266', 'BW': '267',
  'SZ': '268', 'KM': '269', 'ER': '291', 'AW': '297', 'FO': '298',
  'GL': '299', 'GI': '350', 'PT': '351', 'LU': '352', 'IE': '353',
  'IS': '354', 'AL': '355', 'MT': '356', 'CY': '357', 'FI': '358',
  'BG': '359', 'LT': '370', 'LV': '371', 'EE': '372', 'MD': '373',
  'AM': '374', 'BY': '375', 'AD': '376', 'MC': '377', 'SM': '378',
  'UA': '380', 'RS': '381', 'ME': '382', 'XK': '383', 'HR': '385',
  'SI': '386', 'BA': '387', 'MK': '389', 'CZ': '420', 'SK': '421',
  'LI': '423', 'BZ': '501', 'GT': '502', 'SV': '503', 'HN': '504',
  'NI': '505', 'CR': '506', 'PA': '507', 'HT': '509', 'GP': '590',
  'BO': '591', 'GY': '592', 'EC': '593', 'PY': '595', 'MQ': '596',
  'SR': '597', 'UY': '598', 'CW': '599', 'TL': '670', 'BN': '673',
  'PG': '675', 'TO': '676', 'SB': '677', 'VU': '678', 'FJ': '679',
  'WS': '685', 'PF': '689', 'NC': '687', 'HK': '852', 'MO': '853',
  'KH': '855', 'LA': '856', 'BD': '880', 'TW': '886', 'MV': '960',
  'LB': '961', 'JO': '962', 'SY': '963', 'IQ': '964', 'KW': '965',
  'SA': '966', 'YE': '967', 'OM': '968', 'PS': '970', 'AE': '971',
  'IL': '972', 'BH': '973', 'QA': '974', 'BT': '975', 'MN': '976',
  'NP': '977', 'TJ': '992', 'TM': '993', 'AZ': '994', 'GE': '995',
  'KG': '996', 'UZ': '998',
};

/// Regions whose numbers keep their leading 0 after the country code.
const _keepsLeadingZero = {'IT', 'VA', 'SM'};

/// Regions whose national prefix is 8 rather than 0.
const _trunkEight = {'RU', 'KZ', 'BY'};

/// The country calling code for an ISO 3166 [region] such as "AU", or null
/// when it isn't known.
String? callingCodeFor(String region) => _callingCodes[region.toUpperCase()];

/// [raw] in E.164 form, such as `+61412345678`, or null when it can't be
/// worked out.
///
/// Numbers that already start with `+` or an international prefix (`00`, or
/// `011` in North America) keep their country code. Local numbers take the
/// calling code of [region], the device's country, with the national prefix
/// (usually 0) removed. Short codes such as 000 or 112 return null.
///
/// This is a light formatter for display, matching and messaging. It does
/// not check that the number exists. For full validation, pass the raw
/// number to a library such as libphonenumber.
String? toE164(String raw, {String? region}) {
  final trimmed = raw.trim();
  // Extensions ("x123", "ext. 4") aren't part of E.164.
  final main = trimmed
      .split(RegExp(r'(?:ext\.?|x|#|;|,)', caseSensitive: false))
      .first;
  final plus = main.trimLeft().startsWith('+');
  var digits = main.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;

  final code = region == null ? null : callingCodeFor(region);
  if (plus) return _valid(digits);
  if (digits.startsWith('00')) return _valid(digits.substring(2));
  if (code == '1' && digits.startsWith('011')) {
    return _valid(digits.substring(3));
  }
  if (code == null) return null;

  final upper = region!.toUpperCase();
  if (code == '1') {
    final national = digits.length == 11 && digits.startsWith('1')
        ? digits.substring(1)
        : digits;
    // A North American number is 10 digits, and neither the area code nor
    // the exchange starts with 0 or 1. Without this check a foreign local
    // number such as 0412 345 678 would become +10412345678.
    return RegExp(r'^[2-9]\d\d[2-9]\d{6}$').hasMatch(national)
        ? _valid('1$national')
        : null;
  }
  if (_trunkEight.contains(upper) &&
      digits.startsWith('8') &&
      digits.length == 11) {
    digits = digits.substring(1);
  } else if (!_keepsLeadingZero.contains(upper) && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  // A local number is at least six digits long; shorter ones are service
  // codes.
  if (digits.length < 6) return null;
  return _valid('$code$digits');
}

String? _valid(String digits) {
  // E.164 allows at most 15 digits; real numbers have at least 8 with the
  // country code.
  if (digits.length < 8 || digits.length > 15 || digits.startsWith('0')) {
    return null;
  }
  return '+$digits';
}
