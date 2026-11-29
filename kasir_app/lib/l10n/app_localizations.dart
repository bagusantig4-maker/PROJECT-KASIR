import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_id.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('id')];

  /// Judul aplikasi
  ///
  /// In id, this message translates to:
  /// **'Kasirku'**
  String get appTitle;

  /// Label tab navigasi Kasir
  ///
  /// In id, this message translates to:
  /// **'Kasir'**
  String get navPos;

  /// Label tab navigasi Produk
  ///
  /// In id, this message translates to:
  /// **'Produk'**
  String get navProducts;

  /// Label tab navigasi Transaksi
  ///
  /// In id, this message translates to:
  /// **'Transaksi'**
  String get navTransactions;

  /// Label tab navigasi Laporan
  ///
  /// In id, this message translates to:
  /// **'Laporan'**
  String get navReports;

  /// Label tab navigasi Lainnya
  ///
  /// In id, this message translates to:
  /// **'Lainnya'**
  String get navMore;

  /// Teks tombol bayar
  ///
  /// In id, this message translates to:
  /// **'Bayar'**
  String get btnPay;

  /// Teks tombol simpan
  ///
  /// In id, this message translates to:
  /// **'Simpan'**
  String get btnSave;

  /// Teks tombol batal
  ///
  /// In id, this message translates to:
  /// **'Batal'**
  String get btnCancel;

  /// Placeholder pencarian produk
  ///
  /// In id, this message translates to:
  /// **'Cari produk...'**
  String get searchProduct;

  /// Label total belanja
  ///
  /// In id, this message translates to:
  /// **'Total'**
  String get total;

  /// Label uang kembalian
  ///
  /// In id, this message translates to:
  /// **'Kembalian'**
  String get change;

  /// Metode pembayaran tunai
  ///
  /// In id, this message translates to:
  /// **'Tunai'**
  String get cash;

  /// Metode pembayaran QRIS
  ///
  /// In id, this message translates to:
  /// **'QRIS'**
  String get qris;

  /// Metode pembayaran transfer bank
  ///
  /// In id, this message translates to:
  /// **'Transfer'**
  String get transfer;

  /// Metode pembayaran kasbon atau utang
  ///
  /// In id, this message translates to:
  /// **'Kasbon'**
  String get kasbon;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['id'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'id':
      return AppLocalizationsId();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
