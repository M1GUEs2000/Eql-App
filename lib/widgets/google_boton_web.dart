import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

/// Botón oficial de Google (solo web), con el logo y el texto de Google.
Widget botonGoogleWeb({required bool registro}) => web.renderButton(
  configuration: web.GSIButtonConfiguration(
    text: registro
        ? web.GSIButtonText.signupWith
        : web.GSIButtonText.signinWith,
    shape: web.GSIButtonShape.pill,
    size: web.GSIButtonSize.large,
    theme: web.GSIButtonTheme.outline,
    locale: 'es',
    minimumWidth: 300,
  ),
);
