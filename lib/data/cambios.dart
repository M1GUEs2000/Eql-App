import 'package:flutter/foundation.dart';

import 'models.dart';

/// Las pestañas viven a la vez en un IndexedStack: cuando una hoja guarda algo
/// (una dieta, un plan de gasto, una evaluación) avisa aquí y todas se recargan.
abstract final class Cambios {
  static final version = ValueNotifier<int>(0);

  /// Fecha de la ingesta que la pestaña de dietas debe mostrar al recargarse.
  static String? fechaIngesta;

  /// Fecha del plan de gasto recién creado, que la pestaña de gasto debe mostrar.
  static String? fechaGasto;

  /// Fecha de la evaluación recién creada, que la pestaña de evaluaciones debe mostrar.
  static String? fechaEvaluacion;

  /// Ingesta abierta en "Mis dietas": la pestaña Buscar agrega alimentos ahí.
  static final ingestaActual = ValueNotifier<Ingesta?>(null);

  /// Fecha de una dieta que "Mis dietas" debe abrir y optimizar (la elige el
  /// aviso de dietas sin optimizar); la pestaña la vuelve a null al tomarla.
  static final optimizar = ValueNotifier<String?>(null);

  static void avisar({
    String? fechaIngesta,
    String? fechaGasto,
    String? fechaEvaluacion,
  }) {
    if (fechaIngesta != null) Cambios.fechaIngesta = fechaIngesta;
    if (fechaGasto != null) Cambios.fechaGasto = fechaGasto;
    if (fechaEvaluacion != null) Cambios.fechaEvaluacion = fechaEvaluacion;
    version.value++;
  }
}
