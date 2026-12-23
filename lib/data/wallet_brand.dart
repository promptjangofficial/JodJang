import 'wallet_type.dart';

/// The bank or app a wallet belongs to, in the order they are offered. Stored
/// by name: add new ones freely, never rename or remove one.
enum WalletBrand {
  kbank('KBank', WalletType.bank),
  krungthai('Krungthai', WalletType.bank, also: 'NEXT'),
  baac('BAAC', WalletType.bank),
  scb('SCB', WalletType.bank),
  bangkokBank('Bangkok Bank', WalletType.bank),
  krungsri('Krungsri', WalletType.bank),
  gsb('GSB', WalletType.bank),
  ttb('ttb', WalletType.bank),
  ghb('GHB', WalletType.bank),
  lineBk('LINE BK', WalletType.bank),
  trueMoney('TrueMoney', WalletType.eWallet),
  paoTang('PaoTang', WalletType.eWallet, also: 'เป๋าตัง'),
  shopeePay('ShopeePay', WalletType.eWallet),
  ktc('KTC', WalletType.credit);

  const WalletBrand(this.title, this.type, {this.also});

  /// Its own name, the same in every language.
  final String title;

  /// What a wallet of it usually is.
  final WalletType type;

  /// Another name wallets of it have.
  final String? also;

  /// The one a wallet called [name] must be, from before wallets had one.
  /// Null for the ready-made cash wallet, which has no name of its own.
  static WalletBrand? named(String? name) => name == null
      ? null
      : values.where((b) => b.title == name || b.also == name).firstOrNull;
}
