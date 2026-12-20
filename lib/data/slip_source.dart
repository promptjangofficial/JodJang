import 'slip_code.dart';

/// Where the money on a slip came from, as far as that can be told: the same
/// for all slips paid from one account or app. Only good for comparing, and
/// part of what is saved, so it must not change. See docs/slip-formats.md.
extension type const SlipSource._(String key) {
  /// Null when nothing tells.
  static SlipSource? of({SlipCode? code, String? name, String words = ''}) {
    // Nothing was paid.
    if (code is AskingCode) return null;
    if (name?.startsWith('PaoTang_') ?? false) return paoTang;
    switch (code) {
      case PaidCode(trueMoney: true):
        return trueMoney;
      case PaidCode(:final bank?):
        return SlipSource._(bank);
      case _:
    }
    if (name?.startsWith('TMN_') ?? false) return trueMoney;
    final lines = [
      for (final line in words.toLowerCase().split('\n'))
        if (line.trim().isNotEmpty) line.replaceAll(_space, ''),
    ];
    // At the top it is whose slip it is. Below, it can be who got the money.
    if (lines.take(2).any((l) => l.contains('truemoney'))) return trueMoney;
    // True App has bills paid with a card as well.
    final method = lines.indexWhere((l) => l.contains('paymentmethod'));
    if (method >= 0 &&
        lines.skip(method).take(2).any((l) => l.contains('truemoney'))) {
      return trueMoney;
    }
    // Others can send money to a G-Wallet, but have no share in it.
    if (lines.any((l) => l.contains('g-wallet')) &&
        lines.any((l) => l.contains(_share))) {
      return paoTang;
    }
    // Krungthai NEXT leaves the QR out now and then.
    if (lines.take(2).any((l) => l.contains('krungthai'))) return krungthai;
    return null;
  }

  static const trueMoney = SlipSource._('trueMoney');
  static const paoTang = SlipSource._('paoTang');

  /// Banks go by their number in the QR.
  static const krungthai = SlipSource._('006');

  static final _space = RegExp(r'\s');
  static final _share = RegExp('สิทธิ|สินค้า/บริการ');
}
