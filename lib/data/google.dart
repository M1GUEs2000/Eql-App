import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'api.dart';

/// Cuenta de Google elegida por el usuario. El [idToken] se manda a la API
/// (auth/google), que lo verifica con Google y saca de ahí el correo.
class CuentaGoogle {
  const CuentaGoogle({
    required this.idToken,
    required this.correo,
    required this.nombre,
  });

  final String idToken;
  final String correo;
  final String nombre;
}

/// Inicio de sesión con Google (proyecto equilibra-516615 en Google Cloud).
abstract final class Google {
  // Client ID "Web": con él Google emite el idToken que verifica el backend.
  static const _clienteServidor =
      '765016381818-hso54c69ondlmeprjlblcvqb55jl0pqo.apps.googleusercontent.com';
  // En iOS también está en Info.plist (GIDClientID).
  static const _clienteIos =
      '765016381818-ehnldoht9qnkvvkg38i58j7trrn5e0ue.apps.googleusercontent.com';

  static Future<void>? _inicio;

  /// Interruptor general: false oculta "Continuar con Google" en el login y el
  /// registro. Apagado para la primera publicación en Play Store; volver a true
  /// cuando el cliente OAuth de Android tenga las huellas SHA-1 de subida y de Play.
  static const _habilitado = false;

  /// Android, iOS y web. En web se usa el botón propio de Google
  /// (ver AccesoGoogle en boton_google.dart), porque ahí no se puede abrir el selector por código.
  static bool get disponible =>
      _habilitado &&
      (kIsWeb ||
          defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<void> iniciar() => _inicio ??= GoogleSignIn.instance.initialize(
    // En web el Client ID Web es el de la página y no admite serverClientId.
    clientId: kIsWeb
        ? _clienteServidor
        : defaultTargetPlatform == TargetPlatform.iOS
        ? _clienteIos
        : null,
    serverClientId: kIsWeb ? null : _clienteServidor,
  );

  static CuentaGoogle _cuenta(GoogleSignInAccount cuenta) {
    final idToken = cuenta.authentication.idToken;
    if (idToken == null) {
      throw const ApiError(
        'Google no devolvió la identificación de la cuenta.',
      );
    }
    return CuentaGoogle(
      idToken: idToken,
      correo: cuenta.email,
      nombre: cuenta.displayName ?? '',
    );
  }

  /// Web: cuentas elegidas con el botón de Google.
  static Stream<CuentaGoogle> get cuentasWeb => GoogleSignIn
      .instance
      .authenticationEvents
      .where((e) => e is GoogleSignInAuthenticationEventSignIn)
      .map((e) => _cuenta((e as GoogleSignInAuthenticationEventSignIn).user));

  /// Muestra el selector de cuentas. null si el usuario lo cerró.
  static Future<CuentaGoogle?> elegir() async {
    try {
      await iniciar();
      return _cuenta(await GoogleSignIn.instance.authenticate());
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      throw ApiError(
        'No se pudo iniciar sesión con Google.\n(${e.code.name}: ${e.description ?? ''})',
      );
    }
  }

  /// Para que el próximo ingreso vuelva a preguntar qué cuenta usar.
  static Future<void> salir() async {
    if (!disponible || _inicio == null) return;
    try {
      await GoogleSignIn.instance.signOut();
    } on Exception {
      // Cerrar la sesión de la app no depende de esto.
    }
  }
}
