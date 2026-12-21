import '../../../../l10n/app_localizations.dart';

/// Rubros soportados por la app.
class IndustryOption {
  const IndustryOption(this.code, this.label);

  final String code;
  final String Function(AppLocalizations l10n) label;
}

const industries = <IndustryOption>[
  IndustryOption('beauty', _beauty),
  IndustryOption('automotive', _automotive),
  IndustryOption('food', _food),
  IndustryOption('events', _events),
  IndustryOption('sports', _sports),
  IndustryOption('home_services', _homeServices),
  IndustryOption('professional', _professional),
  IndustryOption('pets', _pets),
  IndustryOption('rentals', _rentals),
  IndustryOption('other', _other),
];

String _beauty(AppLocalizations l10n) => l10n.industryBeauty;
String _automotive(AppLocalizations l10n) => l10n.industryAutomotive;
String _food(AppLocalizations l10n) => l10n.industryFood;
String _events(AppLocalizations l10n) => l10n.industryEvents;
String _sports(AppLocalizations l10n) => l10n.industrySports;
String _homeServices(AppLocalizations l10n) => l10n.industryHomeServices;
String _professional(AppLocalizations l10n) => l10n.industryProfessional;
String _pets(AppLocalizations l10n) => l10n.industryPets;
String _rentals(AppLocalizations l10n) => l10n.industryRentals;
String _other(AppLocalizations l10n) => l10n.industryOther;

String industryCategoryFor(String? code) {
  switch (code) {
    case 'barberia':
    case 'salon_belleza':
      return 'beauty';
    case 'taller_mecanico':
      return 'automotive';
    case 'veterinaria':
      return 'pets';
    case 'gimnasio':
    case 'academia':
      return 'sports';
    case 'fotografia':
      return 'professional';
    case 'otro':
      return 'other';
  }

  if (code != null && industries.any((option) => option.code == code)) {
    return code;
  }
  return 'other';
}

String? industryCodeForSave({
  required String selectedCategory,
  required String? originalCode,
  required bool selectionChanged,
  required bool isEditing,
}) {
  if (isEditing && !selectionChanged) return originalCode;
  return selectedCategory;
}

/// País con sus valores por defecto de moneda y zona horaria.
class CountryOption {
  const CountryOption({
    required this.code,
    required this.name,
    required this.currency,
    required this.dialCode,
    required this.timezone,
    this.extraTimezones = const [],
  });

  final String code;
  final String name;
  final String currency;

  /// Prefijo telefónico sin `+` (Nicaragua: 505).
  final String dialCode;

  /// Zona horaria principal, la que se asigna al elegir el país.
  final String timezone;

  /// Otras zonas del país (México, Chile, Ecuador…).
  final List<String> extraTimezones;

  List<String> get allTimezones => [timezone, ...extraTimezones];
}

const countries = <CountryOption>[
  CountryOption(
    code: 'NI',
    name: 'Nicaragua',
    currency: 'NIO',
    dialCode: '505',
    timezone: 'America/Managua',
  ),
  CountryOption(
    code: 'CR',
    name: 'Costa Rica',
    currency: 'CRC',
    dialCode: '506',
    timezone: 'America/Costa_Rica',
  ),
  CountryOption(
    code: 'GT',
    name: 'Guatemala',
    currency: 'GTQ',
    dialCode: '502',
    timezone: 'America/Guatemala',
  ),
  CountryOption(
    code: 'HN',
    name: 'Honduras',
    currency: 'HNL',
    dialCode: '504',
    timezone: 'America/Tegucigalpa',
  ),
  CountryOption(
    code: 'SV',
    name: 'El Salvador',
    currency: 'USD',
    dialCode: '503',
    timezone: 'America/El_Salvador',
  ),
  CountryOption(
    code: 'PA',
    name: 'Panamá',
    currency: 'USD',
    dialCode: '507',
    timezone: 'America/Panama',
  ),
  CountryOption(
    code: 'MX',
    name: 'México',
    currency: 'MXN',
    dialCode: '52',
    timezone: 'America/Mexico_City',
    extraTimezones: [
      'America/Tijuana',
      'America/Hermosillo',
      'America/Chihuahua',
      'America/Cancun',
    ],
  ),
  CountryOption(
    code: 'CO',
    name: 'Colombia',
    currency: 'COP',
    dialCode: '57',
    timezone: 'America/Bogota',
  ),
  CountryOption(
    code: 'PE',
    name: 'Perú',
    currency: 'PEN',
    dialCode: '51',
    timezone: 'America/Lima',
  ),
  CountryOption(
    code: 'DO',
    name: 'República Dominicana',
    currency: 'DOP',
    dialCode: '1809',
    timezone: 'America/Santo_Domingo',
  ),
  CountryOption(
    code: 'AR',
    name: 'Argentina',
    currency: 'ARS',
    dialCode: '54',
    timezone: 'America/Argentina/Buenos_Aires',
  ),
  CountryOption(
    code: 'CL',
    name: 'Chile',
    currency: 'CLP',
    dialCode: '56',
    timezone: 'America/Santiago',
    extraTimezones: ['Pacific/Easter'],
  ),
  CountryOption(
    code: 'EC',
    name: 'Ecuador',
    currency: 'USD',
    dialCode: '593',
    timezone: 'America/Guayaquil',
    extraTimezones: ['Pacific/Galapagos'],
  ),
  CountryOption(
    code: 'BO',
    name: 'Bolivia',
    currency: 'BOB',
    dialCode: '591',
    timezone: 'America/La_Paz',
  ),
  CountryOption(
    code: 'PY',
    name: 'Paraguay',
    currency: 'PYG',
    dialCode: '595',
    timezone: 'America/Asuncion',
  ),
  CountryOption(
    code: 'UY',
    name: 'Uruguay',
    currency: 'UYU',
    dialCode: '598',
    timezone: 'America/Montevideo',
  ),
  CountryOption(
    code: 'VE',
    name: 'Venezuela',
    currency: 'VES',
    dialCode: '58',
    timezone: 'America/Caracas',
  ),
  CountryOption(
    code: 'PR',
    name: 'Puerto Rico',
    currency: 'USD',
    dialCode: '1787',
    timezone: 'America/Puerto_Rico',
  ),
];

/// Monedas disponibles, derivadas de los países.
///
/// Se derivan a propósito: así no puede quedar un país sin su moneda por
/// olvidar tocar una segunda lista.
List<String> get currencies {
  final seen = <String>{};
  return [
    for (final country in countries)
      if (seen.add(country.currency)) country.currency,
  ];
}

/// Zonas horarias disponibles, derivadas de los países (principal + extra).
List<String> get timezones {
  final seen = <String>{};
  return [
    for (final country in countries)
      for (final zone in country.allTimezones)
        if (seen.add(zone)) zone,
  ];
}

CountryOption countryByCode(String code) {
  return countries.firstWhere(
    (country) => country.code == code,
    orElse: () => countries.first,
  );
}
