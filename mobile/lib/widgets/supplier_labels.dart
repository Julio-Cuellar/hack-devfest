import 'package:flutter/material.dart';

String supplierStatusLabel(String status) => switch (status) {
  'verified' => 'Verificado',
  'pending_verification' => 'Pendiente de verificación',
  'rejected' => 'Rechazado',
  _ => status,
};

/// Par (fondo, texto) del chip de estado del proveedor.
(Color, Color) supplierStatusColors(String status) => switch (status) {
  'verified' => (Colors.green.shade50, Colors.green.shade900),
  'pending_verification' => (Colors.amber.shade50, Colors.brown.shade900),
  'rejected' => (Colors.red.shade50, Colors.red.shade900),
  _ => (Colors.grey.shade100, Colors.grey.shade800),
};

String changeStatusLabel(String status) => switch (status) {
  'pending' => 'Pendiente',
  'approved' => 'Aprobada',
  'rejected' => 'Rechazada',
  _ => status,
};

String supplierEventLabel(String type) => switch (type) {
  'supplier_created' => 'Proveedor dado de alta',
  'supplier_verified' => 'Proveedor verificado',
  'supplier_rejected' => 'Proveedor rechazado',
  'destination_change_requested' => 'Cambio de cuenta solicitado',
  'destination_change_approved' => 'Cambio de cuenta aprobado',
  'destination_change_rejected' => 'Cambio de cuenta rechazado',
  _ => type,
};
