import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/google.dart';
import '../theme/eq_tokens.dart';
import 'google_boton_web_stub.dart'
    if (dart.library.js_interop) 'google_boton_web.dart';

/// Ingreso con Google para el login y el registro. En Android e iOS es
/// [BotonGoogle]; en web, el botón oficial de Google (ahí el selector no se
/// puede abrir por código y la cuenta llega por Google.cuentasWeb).
class AccesoGoogle extends StatefulWidget {
  const AccesoGoogle({
    super.key,
    required this.registro,
    required this.onCuenta,
    required this.onError,
    this.habilitado = true,
  });

  /// Texto "Registrarse con Google" en vez de "Continuar con Google".
  final bool registro;
  final Future<void> Function(CuentaGoogle cuenta) onCuenta;
  final void Function(String mensaje) onError;
  final bool habilitado;

  @override
  State<AccesoGoogle> createState() => _AccesoGoogleState();
}

class _AccesoGoogleState extends State<AccesoGoogle> {
  var _conectando = false;
  Future<void>? _inicioWeb;
  StreamSubscription<CuentaGoogle>? _cuentasWeb;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _inicioWeb = Google.iniciar().then((_) {
        // Si ya se salió de la pantalla, no dejar un listener huérfano.
        if (!mounted) return;
        _cuentasWeb = Google.cuentasWeb.listen(
          _usar,
          onError: (Object e) {
            if (mounted) widget.onError(e is ApiError ? e.detalle : '$e');
          },
        );
      });
    }
  }

  @override
  void dispose() {
    _cuentasWeb?.cancel();
    super.dispose();
  }

  Future<void> _elegirEnMovil() async {
    try {
      final cuenta = await Google.elegir();
      if (cuenta != null) await _usar(cuenta);
    } on ApiError catch (e) {
      if (mounted) widget.onError(e.detalle);
    }
  }

  Future<void> _usar(CuentaGoogle cuenta) async {
    if (!mounted || _conectando || !widget.habilitado) return;
    // En web todas las pantallas abiertas oyen la misma cuenta: solo la visible.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    setState(() => _conectando = true);
    try {
      await widget.onCuenta(cuenta);
    } finally {
      if (mounted) setState(() => _conectando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) {
      return BotonGoogle(
        texto: widget.registro
            ? 'Registrarse con Google'
            : 'Continuar con Google',
        cargando: _conectando,
        onPressed: widget.habilitado ? _elegirEnMovil : null,
      );
    }
    return FutureBuilder<void>(
      future: _inicioWeb,
      builder: (context, estado) {
        // El botón oficial no se puede deshabilitar: mientras tanto, el spinner.
        if (estado.connectionState != ConnectionState.done ||
            _conectando ||
            !widget.habilitado) {
          return const Center(
            child: SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        if (estado.hasError) {
          return Text(
            'Google no está disponible: ${estado.error}',
            textAlign: TextAlign.center,
            style: EqText.bodySm.copyWith(color: EqColors.error),
          );
        }
        return Center(child: botonGoogleWeb(registro: widget.registro));
      },
    );
  }
}

/// Botón "Continuar con Google" y la línea "o" que lo separa del formulario.
// TODO(google): cambiar la "G" de texto por el logo oficial multicolor
// (pautas de marca de Google); revisarlo antes de pasar la pantalla de
// consentimiento de Prueba a Producción.
class BotonGoogle extends StatelessWidget {
  const BotonGoogle({
    super.key,
    required this.texto,
    required this.onPressed,
    this.cargando = false,
  });

  final String texto;
  final VoidCallback? onPressed;
  final bool cargando;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: cargando ? null : onPressed,
      icon: cargando
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Text(
              'G',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Color(0xFF4285F4),
              ),
            ),
      label: Text(texto),
    );
  }
}

class SeparadorO extends StatelessWidget {
  const SeparadorO({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: EqSpace.md),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: EqSpace.sm),
            child: Text('o', style: EqText.bodySm),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}
