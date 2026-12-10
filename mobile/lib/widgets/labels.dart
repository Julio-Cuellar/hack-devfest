import 'package:flutter/material.dart';

String roleLabel(String role) => switch (role) {
  'owner' => 'Dueño',
  'accountant' => 'Contador',
  _ => role,
};

String statusLabel(String status) => switch (status) {
  'pending' => 'Pendiente',
  'blocked' => 'Bloqueada',
  'review_in_progress' => 'Revisión en curso',
  'review_requested' => 'Revisión solicitada',
  'review_unconfirmed' => 'Revisión sin confirmar',
  'rejected' => 'Rechazada',
  _ => status,
};

/// Par (fondo, texto) del chip de estado.
(Color, Color) statusColors(String status) => switch (status) {
  'pending' => (Colors.blue.shade50, Colors.blue.shade900),
  'blocked' => (Colors.red.shade50, Colors.red.shade900),
  'review_in_progress' => (Colors.indigo.shade50, Colors.indigo.shade900),
  'review_requested' => (Colors.green.shade50, Colors.green.shade900),
  'review_unconfirmed' => (Colors.amber.shade50, Colors.brown.shade900),
  'rejected' => (Colors.grey.shade200, Colors.grey.shade800),
  _ => (Colors.grey.shade100, Colors.grey.shade800),
};

String eventLabel(String type) => switch (type) {
  'order_created' => 'Orden creada',
  'order_blocked' => 'Orden bloqueada',
  'order_rejected' => 'Orden rechazada',
  'review_started' => 'Revisión iniciada',
  'review_requested' => 'Solicitud de revisión registrada',
  'review_read_only' => 'Revisión en solo lectura',
  'review_failed' => 'Revisión fallida',
  'review_unconfirmed' => 'Revisión sin confirmar',
  'review_unavailable' => 'Revisión no disponible',
  _ => type,
};

String integrationModeLabel(String mode) =>
    mode == 'simulated' ? 'Simulación' : mode;

String formatDate(DateTime d) {
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(l.day)}/${two(l.month)}/${l.year} '
      '${two(l.hour)}:${two(l.minute)}:${two(l.second)}';
}

/// Solo la fecha (día/mes/año) en hora local.
String formatDay(DateTime d) {
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(l.day)}/${two(l.month)}/${l.year}';
}

String invitationStatusLabel(String status) => switch (status) {
  'pending' => 'Pendiente',
  'accepted' => 'Aceptada',
  'revoked' => 'Revocada',
  'expired' => 'Vencida',
  _ => status,
};
