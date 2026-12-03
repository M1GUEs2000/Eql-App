import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/eq_tokens.dart';
import 'user_menu.dart';

/// Barra superior de todas las pantallas, con un solo diseño: a la izquierda un
/// círculo de 34 (el usuario, o volver en las secundarias) y a la derecha los
/// botones de la pantalla ([acciones]: crear, eliminar, optimizar…).
/// Con [titulo] (pantallas secundarias) el círculo es "volver" y va el título.
class EqTopBar extends StatelessWidget implements PreferredSizeWidget {
  const EqTopBar({
    super.key,
    this.titulo,
    this.acciones = const [],
    this.flotante = false,
  });

  final String? titulo;
  final List<Widget> acciones;

  /// Sin franja de fondo: solo los botones flotan sobre el contenido. La
  /// pantalla debe usar `extendBodyBehindAppBar` y dejar el espacio de la barra
  /// arriba de su contenido (ver [espacioBarra]).
  final bool flotante;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final secundaria = titulo != null;
    return AppBar(
      backgroundColor: flotante ? Colors.transparent : null,
      flexibleSpace: flotante ? const _Velo() : null,
      automaticallyImplyLeading: false,
      // Center: el slot leading fuerza 56×56 y estiraría el círculo de 34.
      leading: Center(child: secundaria ? const _Volver() : const UserMenu()),
      titleSpacing: 0,
      title: secundaria ? Text(titulo!) : null,
      actions: [
        for (final (i, a) in acciones.indexed) ...[
          if (i > 0) const SizedBox(width: EqSpace.md),
          a,
        ],
        const SizedBox(width: EqSpace.md),
      ],
    );
  }
}

/// "Volver" con el mismo círculo de contorno verde que el botón del usuario.
class _Volver extends StatelessWidget {
  const _Volver();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () => Navigator.maybePop(context),
      tooltip: 'Volver',
      style: IconButton.styleFrom(
        fixedSize: const Size.square(34),
        minimumSize: const Size.square(34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.zero,
        shape: const CircleBorder(),
        backgroundColor: EqColors.surface,
        side: BorderSide(color: EqColors.primary, width: 1.5),
      ),
      icon: Icon(Icons.arrow_back, size: 20, color: EqColors.primary),
    );
  }
}

/// Fondo de la barra flotante, como en iOS/WhatsApp: lo que pasa por detrás
/// se ve borroso y tapado por el color de fondo (blanco en claro, oscuro en
/// oscuro), con más fuerza arriba y desvaneciéndose hasta el borde inferior
/// de los botones.
class _Velo extends StatelessWidget {
  const _Velo();

  // Desenfoques apilados: cada capa llega a una fracción del alto, así arriba
  // se suman todas (Flutter no tiene desenfoque progresivo). Ninguna baja del
  // 70 %: donde termina cada una el color todavía tapa más de la mitad, y el
  // último tramo es solo color, así no se ve dónde acaba.
  static const _capas = [0.7, 0.55, 0.4, 0.25];
  static const _pasos = [0.0, 0.4, 0.6, 0.75, 0.85, 0.93, 1.0];
  static const _alfas = [0.94, 0.88, 0.74, 0.5, 0.26, 0.08, 0.0];

  @override
  Widget build(BuildContext context) {
    final fondo = EqColors.bg;
    return LayoutBuilder(
      builder: (context, c) => Stack(
        fit: StackFit.expand,
        children: [
          for (final f in _capas)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: c.maxHeight * f,
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                // Curva suave (tipo ease-out) hasta 0: sin escalón al final.
                colors: [for (final a in _alfas) fondo.withValues(alpha: a)],
                stops: _pasos,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Alto que ocupa una [EqTopBar.flotante] (barra + zona del sistema) para
/// empujar el contenido que arranca debajo de ella.
double espacioBarra(BuildContext context) =>
    kToolbarHeight + MediaQuery.paddingOf(context).top;
