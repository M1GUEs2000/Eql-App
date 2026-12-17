import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'api.dart';

/// Seguimiento de uso: el código de visitante de esta instalación y el aviso
/// de cada pantalla que se abre (grupo «Seguimiento de uso» de la API).
///
/// La app solo avisa lo que el usuario ve. Lo que ejecuta (guardar, eliminar...)
/// ya lo registra el servidor y no se manda desde aquí. Los IdPagina tienen que
/// existir en el catálogo del servidor; uno desconocido se rechaza con 400.
abstract final class Seguimiento {
  static const _almacen = FlutterSecureStorage();
  static const _claveVisitante = 'visitante';
  static const _espera = Duration(seconds: 20);
  static final _formato = RegExp(r'^[0-9a-f]{32}$');

  /// Lee el código de visitante o, la primera vez, lo genera y lo guarda.
  /// Desde entonces [Api] lo manda en el encabezado X-Equilibra-Visitante.
  static Future<void> cargar() async {
    String? guardado;
    try {
      guardado = await _almacen.read(key: _claveVisitante);
    } on Exception {
      guardado = null;
    }
    if (guardado != null && _formato.hasMatch(guardado)) {
      Api.visitante = guardado;
      return;
    }
    Api.visitante = _nuevoCodigo();
    try {
      await _almacen.write(key: _claveVisitante, value: Api.visitante);
    } on Exception {
      // Sin almacenamiento se usa igual durante esta ejecución.
    }
  }

  /// GUID v4 sin guiones: 32 caracteres hexadecimales en minúsculas.
  static String _nuevoCodigo() {
    final azar = Random.secure();
    final bytes = List<int>.generate(16, (_) => azar.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // versión 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // variante RFC 4122
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Pantalla con sesión: POST seguimiento/pantalla con el token.
  /// Sin sesión no hace nada.
  static void pantalla(String idPagina, {String? detalle}) {
    if (Api.token == null) return;
    _enviar('seguimiento/pantalla', {
      'IdPagina': idPagina,
      if (detalle != null && detalle.isNotEmpty) 'Detalle': detalle,
    }, conToken: true);
  }

  /// Pantalla antes del login: POST seguimiento/visita, sin token.
  static void visita(String idPagina) =>
      _enviar('seguimiento/visita', {'IdPagina': idPagina}, conToken: false);

  /// En segundo plano y sin tocar el estado de [Api] (caché, último mensaje,
  /// sesión perdida): si falla, se ignora.
  static void _enviar(
    String ruta,
    Map<String, Object?> cuerpo, {
    required bool conToken,
  }) {
    unawaited(() async {
      try {
        await http
            .post(
              Uri.parse('${Api.base}/$ruta'),
              headers: {
                ...Api.encabezados(conToken: conToken),
                'Content-Type': 'application/json; charset=utf-8',
              },
              body: utf8.encode(jsonEncode(cuerpo)),
            )
            .timeout(_espera);
      } catch (_) {
        // El seguimiento nunca interrumpe a la app.
      }
    }());
  }
}

/// Avisa una vez, al aparecer, que se abrió [child]. Para pantallas sin estado
/// propio; con [sinSesion] usa seguimiento/visita.
class PantallaSeguida extends StatefulWidget {
  const PantallaSeguida(
    this.idPagina, {
    super.key,
    required this.child,
    this.detalle,
    this.sinSesion = false,
  });

  final String idPagina;
  final String? detalle;
  final bool sinSesion;
  final Widget child;

  @override
  State<PantallaSeguida> createState() => _PantallaSeguidaState();
}

class _PantallaSeguidaState extends State<PantallaSeguida> {
  @override
  void initState() {
    super.initState();
    if (widget.sinSesion) {
      Seguimiento.visita(widget.idPagina);
    } else {
      Seguimiento.pantalla(widget.idPagina, detalle: widget.detalle);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
