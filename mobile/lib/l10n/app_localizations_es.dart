// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Citurno';

  @override
  String get commonRetry => 'Reintentar';

  @override
  String get commonCancel => 'Cancelar';

  @override
  String get commonLoading => 'Cargando...';

  @override
  String get commonSoon => 'Próximamente';

  @override
  String get authSignInTitle => 'Bienvenido de nuevo';

  @override
  String get authSignInSubtitle => 'Inicia sesión para administrar tu agenda.';

  @override
  String get authEmail => 'Correo electrónico';

  @override
  String get authPassword => 'Contraseña';

  @override
  String get authSignIn => 'Entrar';

  @override
  String get authForgotPassword => '¿Olvidaste tu contraseña?';

  @override
  String get authNoAccount => '¿No tienes cuenta?';

  @override
  String get authCreateAccount => 'Crear cuenta';

  @override
  String get authRegisterTitle => 'Crea tu cuenta';

  @override
  String get authRegisterSubtitle =>
      'Empieza a organizar las citas de tu negocio.';

  @override
  String get authFullName => 'Nombre completo';

  @override
  String get authPhoneOptional => 'Teléfono (opcional)';

  @override
  String get authRegister => 'Registrarme';

  @override
  String get authHaveAccount => '¿Ya tienes cuenta?';

  @override
  String get authResetTitle => 'Recuperar contraseña';

  @override
  String get authResetSubtitle =>
      'Te enviaremos un enlace para restablecer tu contraseña.';

  @override
  String get authSendResetLink => 'Enviar enlace';

  @override
  String get authResetSent =>
      'Revisa tu correo: enviamos un enlace para restablecer la contraseña.';

  @override
  String get authConfirmEmailSent =>
      'Te enviamos un correo para confirmar tu cuenta. Confírmalo y vuelve a entrar.';

  @override
  String get validationRequired => 'Este campo es obligatorio';

  @override
  String get validationEmail => 'Ingresa un correo válido';

  @override
  String get validationPasswordLength =>
      'La contraseña debe tener al menos 8 caracteres';

  @override
  String get validationNameLength =>
      'El nombre debe tener al menos 3 caracteres';

  @override
  String get errorGeneric => 'Ocurrió un error. Intenta de nuevo.';

  @override
  String get errorInvalidCredentials => 'Correo o contraseña incorrectos.';

  @override
  String get errorEmailNotConfirmed =>
      'Debes confirmar tu correo antes de entrar.';

  @override
  String get errorEmailInUse => 'Ese correo ya está registrado.';

  @override
  String get errorNetwork => 'Sin conexión. Revisa tu red e intenta otra vez.';

  @override
  String get errorWeakPassword => 'La contraseña es demasiado débil.';

  @override
  String get errorTooManyAttempts =>
      'Demasiados registros seguidos. Espera unos minutos e inténtalo de nuevo.';

  @override
  String get onboardingTitle => 'Cuéntanos de tu negocio';

  @override
  String get onboardingSubtitle => 'Con estos datos armamos tu agenda.';

  @override
  String get onboardingBusinessName => 'Nombre del negocio';

  @override
  String get onboardingIndustry => 'Rubro';

  @override
  String get onboardingCountry => 'País';

  @override
  String get onboardingCurrency => 'Moneda';

  @override
  String get onboardingTimezone => 'Zona horaria';

  @override
  String get onboardingCreate => 'Crear negocio';

  @override
  String get onboardingNameRequired => 'Escribe el nombre de tu negocio';

  @override
  String get industryBarberia => 'Barbería';

  @override
  String get industrySalon => 'Salón de belleza';

  @override
  String get industryTaller => 'Taller mecánico';

  @override
  String get industryVeterinaria => 'Veterinaria';

  @override
  String get industryGimnasio => 'Gimnasio';

  @override
  String get industryAcademia => 'Academia';

  @override
  String get industryFotografia => 'Fotografía';

  @override
  String get industryOtro => 'Otro';

  @override
  String get navAppointments => 'Agenda';

  @override
  String get navClients => 'Clientes';

  @override
  String get navPlan => 'Plan';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get homeTodayEmpty => 'Tu agenda del día se verá aquí.';

  @override
  String get settingsAppearance => 'Apariencia';

  @override
  String get settingsThemeSystem => 'Sistema';

  @override
  String get settingsThemeLight => 'Claro';

  @override
  String get settingsThemeDark => 'Oscuro';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get settingsLanguageSpanish => 'Español';

  @override
  String get settingsLanguageEnglish => 'Inglés';

  @override
  String get settingsAccount => 'Cuenta';

  @override
  String get settingsSignOut => 'Cerrar sesión';

  @override
  String get settingsBusiness => 'Negocio';

  @override
  String get settingsPrivacy => 'Política de privacidad';

  @override
  String get settingsTerms => 'Términos del servicio';

  @override
  String get settingsDeleteAccount => 'Eliminar cuenta';

  @override
  String get deleteAccountTitle => '¿Eliminar tu cuenta?';

  @override
  String get deleteAccountMessage =>
      'Se borrarán tu cuenta, tu negocio, tus clientes, servicios, empleados y todas las citas. Esta acción no se puede deshacer.';

  @override
  String get deleteAccountConfirm => 'Eliminar definitivamente';

  @override
  String get deleteAccountSuccess => 'Tu cuenta fue eliminada.';

  @override
  String get deleteAccountError =>
      'No se pudo eliminar la cuenta. Intenta de nuevo.';

  @override
  String get businessManageTitle => 'Mi negocio';

  @override
  String get businessNameLabel => 'Nombre del negocio';

  @override
  String get businessPhoneLabel => 'Teléfono del negocio';

  @override
  String get businessEdit => 'Editar datos';

  @override
  String get businessEditTitle => 'Datos del negocio';

  @override
  String get businessNewTitle => 'Nuevo negocio';

  @override
  String get businessSave => 'Guardar cambios';

  @override
  String get businessCreate => 'Crear negocio';

  @override
  String get businessSwitch => 'Tus negocios';

  @override
  String get businessSwitchHint => 'Elige con qué negocio quieres trabajar.';

  @override
  String get businessAdd => 'Agregar negocio';

  @override
  String get businessAddProTitle => 'Necesitas el plan Pro';

  @override
  String get businessAddProMessage =>
      'El plan Gratis permite un solo negocio. Con Pro puedes administrar varios desde la misma cuenta.';

  @override
  String get businessAddProAction => 'Ver planes';

  @override
  String get validationPhoneLength =>
      'El teléfono debe tener al menos 6 dígitos';

  @override
  String get billingCurrentPlan => 'Plan actual';

  @override
  String get billingPlanFree => 'Gratis';

  @override
  String get billingSoon =>
      'Los planes de pago estarán disponibles en la Fase 3.';

  @override
  String get placeholderPhaseTwo => 'Esta sección se habilita en la Fase 2.';

  @override
  String get configMissingTitle => 'Falta configuración';

  @override
  String get configMissingMessage =>
      'Define SUPABASE_URL y SUPABASE_ANON_KEY al compilar la app (ver README).';

  @override
  String get commonSave => 'Guardar';

  @override
  String get commonDelete => 'Eliminar';

  @override
  String get commonEdit => 'Editar';

  @override
  String get commonClose => 'Cerrar';

  @override
  String get commonAdd => 'Agregar';

  @override
  String get commonSearch => 'Buscar';

  @override
  String get commonAll => 'Todos';

  @override
  String commonMinutes(int count) {
    return '$count min';
  }

  @override
  String get statusPendiente => 'Pendiente';

  @override
  String get statusConfirmada => 'Confirmada';

  @override
  String get statusCompletada => 'Completada';

  @override
  String get statusCancelada => 'Cancelada';

  @override
  String get statusNoAsistio => 'No asistió';

  @override
  String get agendaToday => 'Hoy';

  @override
  String get agendaDay => 'Día';

  @override
  String get agendaWeek => 'Semana';

  @override
  String get agendaEmptyDay => 'No hay citas para este día.';

  @override
  String get agendaEmptyWeek => 'No hay citas esta semana.';

  @override
  String get agendaNewAppointment => 'Nueva cita';

  @override
  String get agendaWhatsapp => 'Abrir WhatsApp';

  @override
  String agendaTotalDay(int count) {
    return '$count citas';
  }

  @override
  String get appointmentDetailTitle => 'Detalle de la cita';

  @override
  String get appointmentClient => 'Cliente';

  @override
  String get appointmentService => 'Servicio';

  @override
  String get appointmentStaff => 'Empleado';

  @override
  String get appointmentWhen => 'Fecha y hora';

  @override
  String get appointmentPrice => 'Precio';

  @override
  String get appointmentNotes => 'Notas';

  @override
  String get appointmentChangeStatus => 'Cambiar estado';

  @override
  String get appointmentConfirm => 'Confirmar';

  @override
  String get appointmentComplete => 'Marcar completada';

  @override
  String get appointmentNoShow => 'No asistió';

  @override
  String get appointmentCancel => 'Cancelar cita';

  @override
  String get appointmentCancelReason => 'Motivo (opcional)';

  @override
  String get appointmentUpdated => 'Cita actualizada';

  @override
  String get newAppointmentTitle => 'Nueva cita';

  @override
  String get newAppointmentClient => '1. Cliente';

  @override
  String get newAppointmentService => '2. Servicio';

  @override
  String get newAppointmentSlot => '3. Horario';

  @override
  String get newAppointmentStaff => 'Empleado';

  @override
  String get newAppointmentAnyStaff => 'Cualquiera';

  @override
  String get newAppointmentNoSlots => 'No hay horarios libres ese día.';

  @override
  String get newAppointmentPickSlot => 'Elige el horario del servicio';

  @override
  String get newAppointmentCreated => 'Cita creada';

  @override
  String get newAppointmentNeedService => 'Elige un servicio para ver horarios';

  @override
  String get newClientInline => 'Cliente nuevo';

  @override
  String get clientsTitle => 'Clientes';

  @override
  String get clientsSearchHint => 'Buscar por nombre o teléfono';

  @override
  String get clientsEmpty => 'Aún no tienes clientes registrados.';

  @override
  String get clientNew => 'Nuevo cliente';

  @override
  String get clientName => 'Nombre completo';

  @override
  String get clientPhone => 'Teléfono con código de país';

  @override
  String get clientNotes => 'Notas';

  @override
  String get clientHistory => 'Historial de visitas';

  @override
  String get clientNoVisits => 'Sin visitas registradas.';

  @override
  String get clientSaved => 'Cliente guardado';

  @override
  String get clientDeleteConfirm => '¿Eliminar este cliente?';

  @override
  String get clientHasVisits =>
      'No se puede eliminar: tiene citas registradas.';

  @override
  String get servicesTitle => 'Servicios';

  @override
  String get servicesEmpty => 'Agrega tu primer servicio.';

  @override
  String get serviceNew => 'Nuevo servicio';

  @override
  String get serviceName => 'Nombre del servicio';

  @override
  String get serviceDuration => 'Duración (minutos)';

  @override
  String get servicePrice => 'Precio';

  @override
  String get serviceSaved => 'Servicio guardado';

  @override
  String get servicesManagement => 'Servicios';

  @override
  String get staffTitle => 'Empleados';

  @override
  String get staffEmpty => 'Agrega a tu primer empleado.';

  @override
  String get staffNew => 'Nuevo empleado';

  @override
  String get staffName => 'Nombre del empleado';

  @override
  String get staffSaved => 'Empleado guardado';

  @override
  String get staffManagement => 'Empleados y horarios';

  @override
  String get staffScheduleTitle => 'Horario semanal';

  @override
  String get staffScheduleEmpty => 'Sin horario: no aparecerá disponible.';

  @override
  String get staffScheduleSaved => 'Horario guardado';

  @override
  String get staffBlocksTitle => 'Bloqueos';

  @override
  String get staffBlocksEmpty => 'Sin vacaciones ni descansos.';

  @override
  String get staffBlockNew => 'Nuevo bloqueo';

  @override
  String get staffBlockKind => 'Tipo';

  @override
  String get staffBlockVacation => 'Vacaciones';

  @override
  String get staffBlockBreak => 'Descanso';

  @override
  String get staffBlockOther => 'Otro';

  @override
  String get staffBlockReason => 'Motivo (opcional)';

  @override
  String get staffBlockRange => 'Desde / hasta';

  @override
  String get weekdaySunday => 'Domingo';

  @override
  String get weekdayMonday => 'Lunes';

  @override
  String get weekdayTuesday => 'Martes';

  @override
  String get weekdayWednesday => 'Miércoles';

  @override
  String get weekdayThursday => 'Jueves';

  @override
  String get weekdayFriday => 'Viernes';

  @override
  String get weekdaySaturday => 'Sábado';

  @override
  String get errorConflict => 'Ese horario ya está ocupado.';

  @override
  String get errorPermission => 'Tu rol no permite esta acción.';

  @override
  String get errorNotFound => 'No se encontró el registro.';

  @override
  String get errorSave => 'No se pudo guardar. Intenta de nuevo.';

  @override
  String get errorBackend =>
      'No se pudo conectar con el servidor de disponibilidad.';

  @override
  String get billingTitle => 'Tu plan';

  @override
  String billingRenewsOn(String date) {
    return 'Se renueva el $date';
  }

  @override
  String billingExpiresOn(String date) {
    return 'Vence el $date';
  }

  @override
  String get billingNoRenewal => 'Renovación desactivada';

  @override
  String get billingStatusActive => 'Activo';

  @override
  String get billingStatusGrace => 'Periodo de gracia';

  @override
  String get billingStatusPaused => 'En pausa';

  @override
  String get billingStatusCanceled => 'Cancelado';

  @override
  String get billingStatusExpired => 'Vencido';

  @override
  String get billingStatusPending => 'Pendiente de pago';

  @override
  String get billingManage => 'Administrar en Google Play';

  @override
  String get billingUpgrade => 'Mejorar plan';

  @override
  String get billingRecommended => 'Recomendado';

  @override
  String get billingCurrent => 'Plan actual';

  @override
  String get billingChoose => 'Elegir plan';

  @override
  String get billingRestore => 'Restaurar compras';

  @override
  String get billingPriceUnavailable => 'Precio no disponible';

  @override
  String get billingPurchasePending => 'Procesando la compra...';

  @override
  String get billingPurchaseSuccess => '¡Listo! Tu plan ya está activo.';

  @override
  String get billingPurchaseError => 'No se pudo completar la compra.';

  @override
  String get billingPurchaseWaiting =>
      'Tu pago está pendiente de confirmación por Google Play. El plan se activará en cuanto se apruebe.';

  @override
  String get billingPendingVerificationHelp =>
      'Ya se cobró tu compra, pero no pudimos verificarla. Reintenta para activar el plan.';

  @override
  String get billingRetryVerification => 'Reintentar verificación';

  @override
  String get billingRestoreStarted => 'Buscando compras anteriores...';

  @override
  String get billingRestoreEmpty => 'No encontramos compras para restaurar.';

  @override
  String get billingStoreUnavailable =>
      'Google Play no está disponible en este dispositivo.';

  @override
  String billingUsageStaff(int used, String limit) {
    return 'Empleados: $used de $limit';
  }

  @override
  String billingUsageAppointments(int used, String limit) {
    return 'Citas este mes: $used de $limit';
  }

  @override
  String billingUsageOnlineBookings(int used, String limit) {
    return 'Enlace público este mes: $used de $limit';
  }

  @override
  String get billingOnlineBookings => 'Reservas en línea';

  @override
  String billingMonthlyLimit(String limit) {
    return '$limit / mes';
  }

  @override
  String get billingUnlimited => 'Ilimitado';

  @override
  String get billingFeatureNoAds => 'Sin anuncios';

  @override
  String get planLimitTitle => 'Límite de tu plan';

  @override
  String planLimitStaff(String limit) {
    return 'Tu plan permite $limit empleado(s) activo(s).';
  }

  @override
  String planLimitAppointments(String limit) {
    return 'Llegaste al límite de $limit citas este mes.';
  }

  @override
  String planLimitOnlineBookings(String limit) {
    return 'Llegaste al límite de $limit reservas en línea este mes.';
  }

  @override
  String get planLimitGeneric => 'Alcanzaste el límite de tu plan actual.';

  @override
  String get planLimitUpgrade => 'Ver planes';

  @override
  String get planLimitLater => 'Ahora no';

  @override
  String get navIncome => 'Ingresos';

  @override
  String get incomeToday => 'Hoy';

  @override
  String get incomeWeek => 'Semana';

  @override
  String get incomeMonth => 'Mes';

  @override
  String get incomeTotal => 'Total cobrado';

  @override
  String incomeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count citas cobradas',
      one: '1 cita cobrada',
    );
    return '$_temp0';
  }

  @override
  String get incomeAverage => 'Ticket promedio';

  @override
  String get incomeByDay => 'Por día';

  @override
  String get incomeByMethod => 'Por medio de pago';

  @override
  String get incomeByService => 'Por servicio';

  @override
  String get incomeByStaff => 'Por empleado';

  @override
  String get incomeEmpty => 'Aún no hay cobros en este periodo.';

  @override
  String get incomeEmptyHint =>
      'Abre una cita y usa «Registrar pago» para anotar lo que cobraste.';

  @override
  String get incomeMethodCash => 'Efectivo';

  @override
  String get incomeMethodTransfer => 'Transferencia';

  @override
  String get incomeMethodCard => 'Tarjeta';

  @override
  String get incomeMethodOther => 'Otro';

  @override
  String get incomeMethodNone => 'Sin medio';

  @override
  String get paymentTitle => 'Pago';

  @override
  String get paymentStatusPaid => 'Cobrada';

  @override
  String get paymentStatusUnpaid => 'Sin cobrar';

  @override
  String get paymentRegister => 'Registrar pago';

  @override
  String get paymentUndo => 'Deshacer cobro';

  @override
  String get paymentAmountLabel => 'Importe';

  @override
  String get paymentMethodLabel => 'Medio de pago';

  @override
  String get paymentSave => 'Guardar pago';

  @override
  String get paymentSaved => 'Pago registrado.';

  @override
  String get paymentUndone => 'Cobro eliminado.';

  @override
  String get paymentAmountInvalid => 'Ingresa un importe mayor que cero.';

  @override
  String get paymentMethodRequired => 'Elige un medio de pago.';

  @override
  String paymentPaidOn(String date) {
    return 'Cobrada el $date';
  }

  @override
  String get publicLinkTitle => 'Reservas en línea';

  @override
  String get publicLinkIntro =>
      'Tus clientes reservan solos desde este enlace, sin instalar la app y sin llamarte.';

  @override
  String get publicLinkEnabled => 'Enlace de reservas activo';

  @override
  String get publicLinkEnabledHint =>
      'Cualquiera con el enlace puede ver tus servicios y agendar.';

  @override
  String get publicLinkDisabledHint =>
      'El enlace está apagado: nadie puede reservar por internet.';

  @override
  String get publicLinkCopy => 'Copiar enlace';

  @override
  String get publicLinkCopied => 'Enlace copiado.';

  @override
  String get publicLinkShare => 'Compartir';

  @override
  String publicLinkShareText(String business, String link) {
    return 'Reserva tu cita en $business aquí: $link';
  }

  @override
  String get publicLinkOpen => 'Abrir en el navegador';

  @override
  String get publicLinkQrHint => 'Imprime este código y ponlo en tu local';

  @override
  String get publicLinkQuotaExhausted =>
      'Alcanzaste las reservas en línea de este mes: tus clientes no podrán reservar hasta el próximo.';

  @override
  String get publicLinkHowToTitle => 'Cómo usarlo';

  @override
  String get publicLinkHowTo =>
      'Comparte el enlace por WhatsApp, redes o en tu perfil de Google. Las citas llegan confirmadas a tu agenda con el nombre y el teléfono del cliente.';

  @override
  String get businessAddressLabel => 'Dirección';

  @override
  String get businessAddressHint =>
      'Se muestra a tus clientes en el enlace de reservas';

  @override
  String get businessAddressShownOnLink => 'Visible en el enlace de reservas';

  @override
  String get authJustBooking => 'Solo quiero reservar una cita';

  @override
  String get authContinueWithGoogle => 'Continuar con Google';

  @override
  String get authOrEmail => 'o con tu correo';

  @override
  String get authGoogleEmailExists =>
      'Ya tienes una cuenta con ese correo. Entra con tu contraseña.';

  @override
  String get authGoogleUnavailable =>
      'No se pudo iniciar sesión con Google. Inténtalo de nuevo en un momento.';

  @override
  String get clientBookingTitle => 'Reservar una cita';

  @override
  String get clientBookingIntro =>
      'Reserva sin crear cuenta. Pega el enlace que te compartió el negocio y te llevamos a su página de reservas.';

  @override
  String get clientBookingLinkLabel => 'Enlace o código del negocio';

  @override
  String get clientBookingLinkHint => 'https://…/r/mi-barberia';

  @override
  String get clientBookingOpen => 'Abrir reservas';

  @override
  String get clientBookingInvalid =>
      'Ese enlace no parece de reservas. Pídele al negocio el suyo.';

  @override
  String get clientBookingLast => 'Última reserva';

  @override
  String get clientBookingWhy =>
      '¿No tienes el enlace? Pídeselo al negocio. Si ya reservaste, tu enlace personal aparece arriba.';
}
