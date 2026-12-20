import '../money/money.dart';
import 'day.dart';

/// What the words on a payment slip say, as far as they could be read. What
/// is unsure is left out: no amount is better than a wrong one. See
/// docs/slip-formats.md.
class SlipText {
  const SlipText({this.amount, this.fee, this.at});

  /// [saved] is when the picture was made, [reference] the one in the QR and
  /// [day] the day in it. They tell the month, which is often misread.
  factory SlipText.parse(
    String text, {
    DateTime? saved,
    String? reference,
    Day? day,
  }) {
    final lines = [
      for (final line in text.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    final sums = _Sums(lines);
    final amount = sums.amount;
    return SlipText(
      amount: amount,
      fee: amount == null ? null : sums.fee,
      at: _when(text, saved, reference, day),
    );
  }

  /// What was paid, without the [fee]. Never zero.
  final Money? amount;

  /// Null when there is none.
  final Money? fee;

  /// Where the user was.
  final DateTime? at;

  bool get complete => amount != null && at != null;

  /// This, and what only [other] has. A fee goes with its own amount.
  SlipText or(SlipText other) => SlipText(
    amount: amount ?? other.amount,
    fee: fee ?? (amount == null || amount == other.amount ? other.fee : null),
    at: at ?? other.at,
  );

  /// When the picture was made, from its [name]. Most apps put the time there,
  /// and it stays right when the file is copied, unlike the time of the file.
  static DateTime? timeIn(String? name) {
    if (name == null) return null;
    final stamp = RegExp(r'(?<!\d)1\d{12}(?!\d)').firstMatch(name);
    if (stamp != null) {
      final at = DateTime.fromMillisecondsSinceEpoch(int.parse(stamp[0]!));
      // Other numbers are as long, such as those of people.
      return at.year < 2015 ? null : at;
    }
    final parts = RegExp(
      r'(?<!\d)(20\d\d)[-_]?(\d\d)[-_]?(\d\d)[-_ T]+'
      r'(\d\d)[-_.:]?(\d\d)[-_.:]?(\d\d)(?!\d)',
    ).firstMatch(name);
    if (parts == null) return null;
    final [y, mo, d, h, mi, s] = [
      for (var i = 1; i <= 6; i++) int.parse(parts[i]!),
    ];
    final date = _date(y, mo, d, h, mi);
    return s < 60 ? date?.add(Duration(seconds: s)) : date;
  }
}

/// What a line is about.
enum _Label { amount, fee, left, price, share, paid }

/// The amounts of a slip with their labels.
class _Sums {
  _Sums(List<String> lines) {
    // A label without an amount goes with the next amount: so it is when the
    // two were read as separate lines.
    final open = <_Label>[];
    for (final line in lines) {
      final label = _label(line);
      final of = label ?? (open.length == 1 ? open.single : null);
      final sums = _sums(line, loose: _loose(of));
      if (sums.isEmpty) {
        if (label != null) {
          open.add(label);
        } else if (open.isNotEmpty && _plain(line).length > 3) {
          // Something else came in between.
          _unsure = true;
          open.clear();
        }
        continue;
      }
      // Several labels and then several amounts, or all in one line: which
      // belongs to which is a guess.
      if (sums.length > 1 || (label == null && open.length > 1)) {
        _unsure = true;
        continue;
      }
      if (label != null && open.isNotEmpty) _unsure = true;
      _found.add((of, sums.single.$1, exact: sums.single.exact));
      open.clear();
    }
    if (open.isNotEmpty) _unsure = true;
  }

  /// Exact when baht stood with it.
  final List<(_Label?, Money, {bool exact})> _found = [];

  /// Whether a label was left without its amount. An amount without a label
  /// could then be anything.
  bool _unsure = false;

  Money? _first(_Label? label, {bool exact = false}) => _found
      .where((f) => f.$1 == label && !f.$2.isZero && (f.exact || !exact))
      .map((f) => f.$2)
      .firstOrNull;

  Money? get fee => _first(_Label.fee);

  Money? get amount {
    final price = _first(_Label.price);
    if (price != null || _first(_Label.share, exact: true) != null) {
      // The government pays a share: the three check each other.
      final share = _first(_Label.share);
      final paid = _first(_Label.paid);
      if (price == null || share == null || paid == null) return null;
      return price - share == paid ? paid : null;
    }
    return _first(_Label.amount) ??
        _first(_Label.paid, exact: true) ??
        (_unsure ? null : _first(null));
  }

  /// With a label of PaoTang the baht behind the number need not be readable,
  /// and there are often no satang. It only counts when the three fit.
  static bool _loose(_Label? label) => switch (label) {
    _Label.price || _Label.share || _Label.paid => true,
    _ => false,
  };

  // None of them after a digit and a space: the comma of 18,500.00 is
  // sometimes read as one, and 500.00 would be wrong.
  static final _exact = RegExp(
    r'(?<![\d.,])(?<!\d\s)((?:\d{1,3}(?:,\d{3})+|\d+)\.\d{2})'
    r'\s*(?:บาท|THB)',
  );

  /// The sign of baht is often read as one of the others.
  static final _signed = RegExp(
    r'(?<![\dA-Za-z.,:/-])[฿B8]\s+((?:\d{1,3}(?:,\d{3})+|\d+)\.\d{2})'
    r'(?![\d.,])',
  );
  static final _any = RegExp(
    r'(?<![\d.,])(?<!\d\s)((?:\d{1,3}(?:,\d{3})+|\d{1,6})(?:\.\d{2})?)'
    r'(?![\d.,])',
  );

  static List<(Money, {bool exact})> _sums(String line, {required bool loose}) {
    List<Money> all(RegExp form) => [
      for (final m in form.allMatches(line)) ?Money.tryParse(m[1]!),
    ];
    var found = all(_exact);
    if (found.isEmpty) found = all(_signed);
    if (found.isNotEmpty) return [for (final f in found) (f, exact: true)];
    final last = loose ? all(_any).lastOrNull : null;
    return [if (last != null) (last, exact: false)];
  }

  static final _fee = RegExp(r'\bfees?\b');
  static final _left = RegExp(r'\b(balance|remaining)\b');
  static final _amount = RegExp(r'\bamount\b');

  static _Label? _label(String line) {
    final text = _plain(line);
    final english = line.toLowerCase();
    bool has(String word) => text.contains(word);
    if (has('ธรรมเนย') || _fee.hasMatch(english)) return _Label.fee;
    if (has('คงเหลอ') || _left.hasMatch(english)) return _Label.left;
    if (has('สนคาบรการ') || has('สนคา/บรการ')) return _Label.price;
    // Also read as เจน or เงจน. Not the day it was paid, which ends the same.
    if (text.contains(RegExp('เ.{1,2}นทชาระ'))) return _Label.paid;
    if (has('จานวน') ||
        has('ยอดเงน') ||
        has('ยอดสทธ') ||
        _amount.hasMatch(english)) {
      return _Label.amount;
    }
    // สิทธิ, but not สุทธิ, which is in many names.
    if (has('สทธ') && !line.contains('สุทธ')) return _Label.share;
    return null;
  }
}

/// Without spaces, and without the marks above and below Thai letters, which
/// are read wrongly the most.
String _plain(String text) => text
    .replaceAll(RegExp('ํา|ำ'), 'า')
    .replaceAll(RegExp(r'[\sัิ-ฺ็-๎]'), '')
    .toLowerCase();

const _thai = [
  'มค', 'กพ', 'มีค', 'เมย', 'พค', 'มิย', //
  'กค', 'สค', 'กย', 'ตค', 'พย', 'ธค',
];
const _wholeThai = [
  'มกราคม', 'กุมภาพันธ์', 'มีนาคม', 'เมษายน', 'พฤษภาคม', 'มิถุนายน', //
  'กรกฎาคม', 'สิงหาคม', 'กันยายน', 'ตุลาคม', 'พฤศจิกายน', 'ธันวาคม',
];
const _english = [
  'january', 'february', 'march', 'april', 'may', 'june', //
  'july', 'august', 'september', 'october', 'november', 'december',
];

DateTime? _date(int year, int month, int day, int hour, int minute) {
  if (hour > 23 || minute > 59) return null;
  final date = DateTime(year, month, day, hour, minute);
  return date.month == month && date.day == day ? date : null;
}

/// The hour of the day when [half] is AM or PM.
int _hour(int hour, String? half) => switch (half?.toLowerCase()) {
  'pm' when hour < 12 => hour + 12,
  'am' when hour == 12 => 0,
  _ => hour,
};

DateTime? _when(String text, DateTime? saved, String? reference, Day? known) {
  const time = r'(\d{1,2}):(\d{2})(?!\d)(?::\d{2})?(?:\s*(AM|PM)\b)?';
  // 26/02/2569 10:06
  for (final m in RegExp(
    '(?<!\\d)(\\d{1,2})/(\\d{2})/(25\\d\\d|20\\d\\d)\\s+$time',
    caseSensitive: false,
  ).allMatches(text)) {
    final [d, mo, y, h, mi] = [for (var i = 1; i <= 5; i++) int.parse(m[i]!)];
    final date = _date(y > 2400 ? y - 543 : y, mo, d, _hour(h, m[6]), mi);
    if (date != null) return date;
  }
  // 20 ธ.ค. 2569 - 16:08, 19 ส.ค. 69 14:27, 19 December 2026 02:32
  for (final m in RegExp(
    r'(?<!\d)(\d{1,2})\s+(\S{1,12}(?: \S{1,3})?)\s*(?<!\d)(25\d\d|20\d\d|\d\d)'
    '(?!\\d)[^\\d\\n]{0,4}$time',
    caseSensitive: false,
  ).allMatches(text)) {
    final d = int.parse(m[1]!);
    final written = int.parse(m[3]!);
    final year = switch (written) {
      // 26 is 2026, and 69 is 2569.
      < 43 => written + 2000,
      < 100 => written + 2500 - 543,
      > 2400 => written - 543,
      _ => written,
    };
    final h = _hour(int.parse(m[4]!), m[6]);
    final mi = int.parse(m[5]!);
    final month =
        _monthIn(reference, year, d) ??
        (known != null && known.date.day == d && known.date.year == year
            ? known.date.month
            : null) ??
        _monthOf(m[2]!);
    if (month != null) {
      final date = _date(year, month, d, h, mi);
      if (date != null) return date;
      // Such as 31 February: something else was misread.
      continue;
    }
    // Too long for a month that was misread.
    if (saved == null || _plain(m[2]!).replaceAll('.', '').length > 4) continue;
    // The last month in which it had come when the picture was made.
    final latest = saved.add(const Duration(minutes: 3));
    final earliest = saved.subtract(const Duration(days: 62));
    for (var month = 12; month > 0; month--) {
      final date = _date(year, month, d, h, mi);
      if (date == null || date.isAfter(latest)) continue;
      if (date.isAfter(earliest)) return date;
      break;
    }
  }
  return null;
}

/// The month as it was read, when it is exactly one.
int? _monthOf(String word) {
  final text = word.replaceAll(RegExp(r'[.\s]'), '').toLowerCase();
  final plain = _plain(text);
  for (var i = 0; i < 12; i++) {
    if (text == _thai[i] ||
        plain == _plain(_wholeThai[i]) ||
        text == _english[i] ||
        text == _english[i].substring(0, 3)) {
      return i + 1;
    }
  }
  return null;
}

/// The month in the reference of BAAC and Krungthai, if its day and year are
/// those on the slip. Other references look alike.
int? _monthIn(String? reference, int year, int day) {
  if (reference == null) return null;
  final baac = RegExp(r'^M[TP]I\d{10}(\d)(\d{3})\d+$').firstMatch(reference);
  if (baac != null && year % 10 == int.parse(baac[1]!)) {
    final date = DateTime(year, 1, int.parse(baac[2]!));
    if (date.year == year && date.day == day) return date.month;
  }
  final krungthai = RegExp(r'^C(\d{4})(\d\d)(\d\d)\d+$').firstMatch(reference);
  if (krungthai != null &&
      int.parse(krungthai[1]!) == year &&
      int.parse(krungthai[3]!) == day) {
    final month = int.parse(krungthai[2]!);
    if (month >= 1 && month <= 12) return month;
  }
  return null;
}
