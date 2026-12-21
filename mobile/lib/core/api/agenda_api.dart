import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/billing/domain/plan.dart';
import '../../features/business/domain/business_feature.dart';
import '../../features/group_classes/domain/group_class.dart';
import '../../features/memberships/domain/membership.dart';
import '../../features/orders/domain/order.dart';
import '../../features/quotations/domain/quotation.dart';
import '../../features/rentals/domain/rental.dart';

/// Error devuelto por la API del backend.
class AgendaApiException implements Exception {
  AgendaApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Franja de un hueco libre.
class SlotRange {
  const SlotRange({required this.startsAt, required this.endsAt});

  final DateTime startsAt;
  final DateTime endsAt;
}

/// Disponibilidad de un empleado para un día.
class StaffAvailability {
  const StaffAvailability({
    required this.staffId,
    required this.staffName,
    required this.slots,
  });

  factory StaffAvailability.fromJson(Map<String, dynamic> json) {
    return StaffAvailability(
      staffId: json['staff_id'] as String,
      staffName: json['staff_name'] as String,
      slots: [
        for (final slot in (json['slots'] as List<dynamic>))
          SlotRange(
            startsAt: DateTime.parse(
              (slot as Map<String, dynamic>)['starts_at'] as String,
            ).toLocal(),
            endsAt: DateTime.parse(slot['ends_at'] as String).toLocal(),
          ),
      ],
    );
  }

  final String staffId;
  final String staffName;
  final List<SlotRange> slots;
}

/// Resultado de disponibilidad de un día.
class DayAvailability {
  const DayAvailability({
    required this.timezone,
    required this.durationMinutes,
    required this.staff,
  });

  factory DayAvailability.fromJson(Map<String, dynamic> json) {
    return DayAvailability(
      timezone: json['timezone'] as String? ?? '',
      durationMinutes: (json['service_duration_minutes'] as num).toInt(),
      staff: [
        for (final item in (json['staff'] as List<dynamic>))
          StaffAvailability.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  final String timezone;
  final int durationMinutes;
  final List<StaffAvailability> staff;

  bool get isEmpty => staff.every((entry) => entry.slots.isEmpty);
}

/// Cliente HTTP de la API de Citurno.
///
/// El backend es la fuente de verdad de disponibilidad y de límites del plan.
class AgendaApi {
  AgendaApi({
    required this.baseUrl,
    required SupabaseClient supabaseClient,
    http.Client? httpClient,
    Duration timeout = defaultTimeout,
    Duration verifyTimeout = defaultVerifyTimeout,
  }) : _supabase = supabaseClient,
       _http = httpClient ?? http.Client(),
       _timeout = timeout,
       _verifyTimeout = verifyTimeout;

  final String baseUrl;
  final SupabaseClient _supabase;
  final http.Client _http;
  final Duration _timeout;
  final Duration _verifyTimeout;

  /// Render (plan gratuito) tarda en despertar; sin límite, la petición puede
  /// quedarse colgada para siempre.
  static const defaultTimeout = Duration(seconds: 30);

  /// Verificar una compra tiene un margen mayor: si se corta, el usuario ya
  /// pagó y la compra quedaría sin completar (Google la reembolsa a los 3 días).
  static const defaultVerifyTimeout = Duration(seconds: 60);

  /// Envuelve la petición con un límite de tiempo y un error legible.
  Future<http.Response> _send(
    Future<http.Response> request, {
    Duration? timeout,
  }) async {
    try {
      return await request.timeout(timeout ?? _timeout);
    } on TimeoutException {
      throw AgendaApiException(
        'La conexión tardó demasiado. Revisa tu internet e intenta de nuevo.',
        statusCode: 408,
      );
    }
  }

  Map<String, String> _authHeaders() {
    final token = _supabase.auth.currentSession?.accessToken;
    if (token == null) {
      throw AgendaApiException('Sesión expirada', statusCode: 401);
    }
    return {'Authorization': 'Bearer $token'};
  }

  static String _errorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['detail'] is String) {
        return decoded['detail'] as String;
      }
    } catch (_) {
      // El cuerpo no era JSON: se usa el mensaje genérico.
    }
    return 'No se pudo completar la operación';
  }

  /// Convierte un error HTTP en excepción tipada (402 -> límite de plan).
  static Never _throwFor(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 402 &&
          decoded is Map &&
          decoded['detail'] is Map) {
        throw PlanLimitException.fromDetail(
          Map<String, dynamic>.from(decoded['detail'] as Map),
        );
      }
    } on PlanLimitException {
      rethrow;
    } catch (_) {
      // Se sigue con el error genérico.
    }
    throw AgendaApiException(
      _errorMessage(response.body),
      statusCode: response.statusCode,
    );
  }

  Future<DayAvailability> availability({
    required String businessId,
    required String serviceId,
    required DateTime date,
    String? staffId,
  }) async {
    final query = {
      'service_id': serviceId,
      'date': _dateOnly(date),
      'staff_id': ?staffId,
    };
    final uri = Uri.parse(
      '$baseUrl/api/v1/businesses/$businessId/availability',
    ).replace(queryParameters: query);

    final response = await _send(_http.get(uri, headers: _authHeaders()));
    if (response.statusCode != 200) _throwFor(response);

    return DayAvailability.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Catálogo de planes con sus límites.
  Future<List<Plan>> plans() async {
    final response = await _send(
      _http.get(Uri.parse('$baseUrl/api/v1/billing/plans')),
    );
    if (response.statusCode != 200) _throwFor(response);

    return [
      for (final item in jsonDecode(response.body) as List<dynamic>)
        Plan.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// Plan activo y consumo del negocio.
  Future<Entitlements> entitlements(String businessId) async {
    final response = await _send(
      _http.get(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/entitlements'),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return Entitlements.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Preferencias de módulos del negocio y recomendaciones por categoría.
  Future<BusinessFeatures> businessFeatures(String businessId) async {
    final response = await _send(
      _http.get(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/features'),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return BusinessFeatures.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Guarda todas las preferencias de módulos del negocio.
  Future<BusinessFeatures> updateBusinessFeatures({
    required String businessId,
    required Set<String> enabledFeatures,
  }) async {
    final response = await _send(
      _http.put(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/features'),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'enabled_features': enabledFeatures.toList()..sort(),
        }),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return BusinessFeatures.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Cotizaciones del negocio.
  Future<List<QuotationSummary>> quotations(String businessId) async {
    final response = await _send(
      _http.get(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/quotations'),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return [
      for (final item in jsonDecode(response.body) as List<dynamic>)
        QuotationSummary.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// Detalle de una cotización.
  Future<Quotation> quotation({
    required String businessId,
    required String quotationId,
  }) async {
    final response = await _send(
      _http.get(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/quotations/$quotationId',
        ),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return Quotation.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Crea una cotización en borrador.
  Future<Quotation> createQuotation({
    required String businessId,
    required String clientId,
    required String title,
    required List<QuotationItemDraft> items,
    String? notes,
    DateTime? validUntil,
  }) async {
    final response = await _send(
      _http.post(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/quotations'),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': clientId,
          'title': title,
          'notes': notes,
          'valid_until': validUntil == null ? null : _dateOnly(validUntil),
          'items': [for (final item in items) item.toJson()],
        }),
      ),
    );
    if (response.statusCode != 201) _throwFor(response);

    return Quotation.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Reemplaza el contenido de una cotización que siga en borrador.
  Future<Quotation> updateQuotation({
    required String businessId,
    required String quotationId,
    required String clientId,
    required String title,
    required List<QuotationItemDraft> items,
    String? notes,
    DateTime? validUntil,
  }) async {
    final response = await _send(
      _http.put(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/quotations/$quotationId',
        ),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': clientId,
          'title': title,
          'notes': notes,
          'valid_until': validUntil == null ? null : _dateOnly(validUntil),
          'items': [for (final item in items) item.toJson()],
        }),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return Quotation.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Cambia el estado siguiendo las transiciones permitidas.
  Future<Quotation> updateQuotationStatus({
    required String businessId,
    required String quotationId,
    required String status,
  }) async {
    final response = await _send(
      _http.patch(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/quotations/$quotationId/status',
        ),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({'status': status}),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return Quotation.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Pedidos del negocio.
  Future<List<OrderSummary>> orders(String businessId) async {
    final response = await _send(
      _http.get(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/orders'),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return [
      for (final item in jsonDecode(response.body) as List<dynamic>)
        OrderSummary.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// Detalle de un pedido.
  Future<Order> order({
    required String businessId,
    required String orderId,
  }) async {
    final response = await _send(
      _http.get(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/orders/$orderId'),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return Order.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Registra un pedido nuevo.
  Future<Order> createOrder({
    required String businessId,
    required String clientId,
    required String title,
    required List<OrderItemDraft> items,
    String? notes,
  }) async {
    final response = await _send(
      _http.post(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/orders'),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': clientId,
          'title': title,
          'notes': notes,
          'items': [for (final item in items) item.toJson()],
        }),
      ),
    );
    if (response.statusCode != 201) _throwFor(response);

    return Order.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Reemplaza el contenido de un pedido que aún se puede editar.
  Future<Order> updateOrder({
    required String businessId,
    required String orderId,
    required String clientId,
    required String title,
    required List<OrderItemDraft> items,
    String? notes,
  }) async {
    final response = await _send(
      _http.put(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/orders/$orderId'),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': clientId,
          'title': title,
          'notes': notes,
          'items': [for (final item in items) item.toJson()],
        }),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return Order.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Cambia el estado de un pedido siguiendo las transiciones permitidas.
  Future<Order> updateOrderStatus({
    required String businessId,
    required String orderId,
    required String status,
  }) async {
    final response = await _send(
      _http.patch(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/orders/$orderId/status',
        ),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({'status': status}),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return Order.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  /// Planes de membresía activos del negocio.
  Future<List<MembershipPlan>> membershipPlans(String businessId) async {
    final response = await _send(
      _http.get(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/membership-plans'),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return [
      for (final item in jsonDecode(response.body) as List<dynamic>)
        MembershipPlan.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// Crea un plan de membresía.
  Future<MembershipPlan> createMembershipPlan({
    required String businessId,
    required String name,
    required double price,
    required int durationDays,
    String? description,
  }) async {
    final response = await _send(
      _http.post(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/membership-plans'),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'description': description,
          'price': price,
          'duration_days': durationDays,
        }),
      ),
    );
    if (response.statusCode != 201) _throwFor(response);

    return MembershipPlan.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Actualiza un plan de membresía.
  Future<MembershipPlan> updateMembershipPlan({
    required String businessId,
    required String planId,
    required String name,
    required double price,
    required int durationDays,
    String? description,
  }) async {
    final response = await _send(
      _http.patch(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/membership-plans/$planId',
        ),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'description': description,
          'price': price,
          'duration_days': durationDays,
        }),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return MembershipPlan.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Desactiva un plan de membresía.
  Future<void> deactivateMembershipPlan({
    required String businessId,
    required String planId,
  }) async {
    final response = await _send(
      _http.delete(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/membership-plans/$planId',
        ),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 204) _throwFor(response);
  }

  /// Membresías vendidas del negocio.
  Future<List<Membership>> memberships(String businessId) async {
    final response = await _send(
      _http.get(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/memberships'),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return [
      for (final item in jsonDecode(response.body) as List<dynamic>)
        Membership.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// Detalle de una membresía.
  Future<Membership> membership({
    required String businessId,
    required String membershipId,
  }) async {
    final response = await _send(
      _http.get(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/memberships/$membershipId',
        ),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return Membership.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Vende una membresía a un cliente.
  Future<Membership> createMembership({
    required String businessId,
    required String clientId,
    required String planId,
    DateTime? startsOn,
  }) async {
    final response = await _send(
      _http.post(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/memberships'),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': clientId,
          'plan_id': planId,
          'starts_on': startsOn == null ? null : _dateOnly(startsOn),
        }),
      ),
    );
    if (response.statusCode != 201) _throwFor(response);

    return Membership.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Cancela una membresía.
  Future<Membership> cancelMembership({
    required String businessId,
    required String membershipId,
  }) async {
    final response = await _send(
      _http.post(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/memberships/$membershipId/cancel',
        ),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return Membership.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Recursos alquilables activos del negocio.
  Future<List<RentalResource>> rentalResources(String businessId) async {
    final response = await _send(
      _http.get(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/rental-resources'),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return [
      for (final item in jsonDecode(response.body) as List<dynamic>)
        RentalResource.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// Crea un recurso alquilable.
  Future<RentalResource> createRentalResource({
    required String businessId,
    required String name,
    required double price,
    String? description,
  }) async {
    final response = await _send(
      _http.post(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/rental-resources'),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'description': description,
          'price': price,
        }),
      ),
    );
    if (response.statusCode != 201) _throwFor(response);

    return RentalResource.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Actualiza un recurso alquilable.
  Future<RentalResource> updateRentalResource({
    required String businessId,
    required String resourceId,
    required String name,
    required double price,
    String? description,
  }) async {
    final response = await _send(
      _http.patch(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/rental-resources/$resourceId',
        ),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'description': description,
          'price': price,
        }),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return RentalResource.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Desactiva un recurso alquilable.
  Future<void> deactivateRentalResource({
    required String businessId,
    required String resourceId,
  }) async {
    final response = await _send(
      _http.delete(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/rental-resources/$resourceId',
        ),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 204) _throwFor(response);
  }

  /// Alquileres registrados del negocio.
  Future<List<RentalBooking>> rentalBookings(String businessId) async {
    final response = await _send(
      _http.get(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/rental-bookings'),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return [
      for (final item in jsonDecode(response.body) as List<dynamic>)
        RentalBooking.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// Detalle de un alquiler.
  Future<RentalBooking> rentalBooking({
    required String businessId,
    required String bookingId,
  }) async {
    final response = await _send(
      _http.get(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/rental-bookings/$bookingId',
        ),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return RentalBooking.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Registra un alquiler nuevo.
  Future<RentalBooking> createRentalBooking({
    required String businessId,
    required String clientId,
    required String resourceId,
    required DateTime startsAt,
    required DateTime endsAt,
    required double total,
    String? notes,
  }) async {
    final response = await _send(
      _http.post(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/rental-bookings'),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': clientId,
          'resource_id': resourceId,
          'starts_at': startsAt.toUtc().toIso8601String(),
          'ends_at': endsAt.toUtc().toIso8601String(),
          'total': total,
          'notes': notes,
        }),
      ),
    );
    if (response.statusCode != 201) _throwFor(response);

    return RentalBooking.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Reemplaza los datos de un alquiler editable.
  Future<RentalBooking> updateRentalBooking({
    required String businessId,
    required String bookingId,
    required String clientId,
    required String resourceId,
    required DateTime startsAt,
    required DateTime endsAt,
    required double total,
    String? notes,
  }) async {
    final response = await _send(
      _http.put(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/rental-bookings/$bookingId',
        ),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': clientId,
          'resource_id': resourceId,
          'starts_at': startsAt.toUtc().toIso8601String(),
          'ends_at': endsAt.toUtc().toIso8601String(),
          'total': total,
          'notes': notes,
        }),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return RentalBooking.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Cambia el estado de un alquiler.
  Future<RentalBooking> updateRentalBookingStatus({
    required String businessId,
    required String bookingId,
    required String status,
  }) async {
    final response = await _send(
      _http.patch(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/rental-bookings/$bookingId/status',
        ),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({'status': status}),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return RentalBooking.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Clases grupales activas del negocio.
  Future<List<GroupClass>> groupClasses(String businessId) async {
    final response = await _send(
      _http.get(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/group-classes'),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return [
      for (final item in jsonDecode(response.body) as List<dynamic>)
        GroupClass.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// Detalle de una clase grupal.
  Future<GroupClass> groupClass({
    required String businessId,
    required String classId,
  }) async {
    final response = await _send(
      _http.get(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/group-classes/$classId',
        ),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return GroupClass.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Crea una clase grupal.
  Future<GroupClass> createGroupClass({
    required String businessId,
    required String name,
    required DateTime startsAt,
    required DateTime endsAt,
    required int capacity,
    required double price,
    String? description,
    String? instructor,
  }) async {
    final response = await _send(
      _http.post(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/group-classes'),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'description': description,
          'instructor': instructor,
          'starts_at': startsAt.toUtc().toIso8601String(),
          'ends_at': endsAt.toUtc().toIso8601String(),
          'capacity': capacity,
          'price': price,
        }),
      ),
    );
    if (response.statusCode != 201) _throwFor(response);

    return GroupClass.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Actualiza una clase grupal.
  Future<GroupClass> updateGroupClass({
    required String businessId,
    required String classId,
    required String name,
    required DateTime startsAt,
    required DateTime endsAt,
    required int capacity,
    required double price,
    String? description,
    String? instructor,
  }) async {
    final response = await _send(
      _http.patch(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/group-classes/$classId',
        ),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'description': description,
          'instructor': instructor,
          'starts_at': startsAt.toUtc().toIso8601String(),
          'ends_at': endsAt.toUtc().toIso8601String(),
          'capacity': capacity,
          'price': price,
        }),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return GroupClass.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Desactiva una clase grupal.
  Future<void> deactivateGroupClass({
    required String businessId,
    required String classId,
  }) async {
    final response = await _send(
      _http.delete(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/group-classes/$classId',
        ),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 204) _throwFor(response);
  }

  /// Inscripciones de una clase.
  Future<List<ClassEnrollment>> classEnrollments({
    required String businessId,
    required String classId,
  }) async {
    final response = await _send(
      _http.get(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/group-classes/'
          '$classId/enrollments',
        ),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return [
      for (final item in jsonDecode(response.body) as List<dynamic>)
        ClassEnrollment.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// Inscribe a un cliente en una clase.
  Future<ClassEnrollment> enrollInClass({
    required String businessId,
    required String classId,
    required String clientId,
  }) async {
    final response = await _send(
      _http.post(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/group-classes/'
          '$classId/enrollments',
        ),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({'client_id': clientId}),
      ),
    );
    if (response.statusCode != 201) _throwFor(response);

    return ClassEnrollment.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Cambia el estado de una inscripción.
  Future<ClassEnrollment> updateEnrollmentStatus({
    required String businessId,
    required String classId,
    required String enrollmentId,
    required String status,
  }) async {
    final response = await _send(
      _http.patch(
        Uri.parse(
          '$baseUrl/api/v1/businesses/$businessId/group-classes/'
          '$classId/enrollments/$enrollmentId/status',
        ),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({'status': status}),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);

    return ClassEnrollment.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Verifica una compra de Google Play y devuelve el nuevo estado del plan.
  Future<Entitlements> verifyPurchase({
    required String businessId,
    required String productId,
    required String purchaseToken,
  }) async {
    final response = await _send(
      _http.post(
        Uri.parse('$baseUrl/api/v1/billing/verify'),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'business_id': businessId,
          'product_id': productId,
          'purchase_token': purchaseToken,
        }),
      ),
      timeout: _verifyTimeout,
    );
    if (response.statusCode != 200) _throwFor(response);

    return Entitlements.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// Crea un empleado (el backend aplica el límite del plan).
  Future<Map<String, dynamic>> createStaff({
    required String businessId,
    required String displayName,
    String? phone,
  }) async {
    final response = await _send(
      _http.post(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/staff'),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({'display_name': displayName, 'phone': phone}),
      ),
    );
    if (response.statusCode != 201) _throwFor(response);

    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Crea una cita (el backend valida choques y límite mensual).
  Future<Map<String, dynamic>> createAppointment({
    required String businessId,
    required String clientId,
    required DateTime startsAt,
    String? serviceId,
    String? staffId,
    double? price,
    String? notes,
  }) async {
    final response = await _send(
      _http.post(
        Uri.parse('$baseUrl/api/v1/businesses/$businessId/appointments'),
        headers: {..._authHeaders(), 'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': clientId,
          'service_id': serviceId,
          'staff_id': staffId,
          'starts_at': startsAt.toUtc().toIso8601String(),
          'price': price,
          'notes': notes,
        }),
      ),
    );
    if (response.statusCode != 201) _throwFor(response);

    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Elimina la cuenta del usuario y los datos de sus negocios.
  Future<void> deleteAccount() async {
    final response = await _send(
      _http.delete(
        Uri.parse('$baseUrl/api/v1/account'),
        headers: _authHeaders(),
      ),
    );
    if (response.statusCode != 200) _throwFor(response);
  }

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  void dispose() => _http.close();
}
