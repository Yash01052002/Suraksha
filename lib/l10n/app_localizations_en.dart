// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Suraksha';

  @override
  String get holdForSos => 'HOLD FOR SOS';

  @override
  String get shakeOrHoldHint =>
      'Shake your phone or hold the button to alert your guardians.';

  @override
  String get sendingSos => 'Sending SOS…';

  @override
  String get imSafeCancel => 'I\'m safe — cancel';

  @override
  String get sosActive => 'SOS ACTIVE';

  @override
  String get liveLocationShared =>
      'Your live location is being shared with your guardians.';

  @override
  String get imSafeStop => 'I\'m safe now — stop sharing';

  @override
  String get shareLiveLocation => 'Share live location';

  @override
  String get trustedContacts => 'Trusted contacts';

  @override
  String get shakeSettings => 'Shake to alert';

  @override
  String get onMyWay => 'On my way';

  @override
  String get callPolice => 'Call police';

  @override
  String get helpIsComing => 'Help is coming';

  @override
  String get deleteAccount => 'Delete my account & data';
}
