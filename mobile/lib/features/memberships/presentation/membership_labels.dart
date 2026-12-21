import '../../../l10n/app_localizations.dart';
import '../domain/membership.dart';

String membershipStatusLabel(AppLocalizations l10n, Membership membership) {
  if (membership.status == 'cancelada') return l10n.membershipStatusCancelled;
  return membership.active
      ? l10n.membershipStatusActive
      : l10n.membershipStatusExpired;
}
