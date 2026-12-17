import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/apariencia.dart';
import '../data/seguimiento.dart';
import '../data/sesion.dart';
import '../theme/eq_tokens.dart';
import '../widgets/eq_basicos.dart';
import '../widgets/eq_top_bar.dart';
import '../widgets/hoja_inferior.dart';
import 'bienvenida_screen.dart';

class ConfiguracionScreen extends StatelessWidget {
  const ConfiguracionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const EqTopBar(titulo: 'Configuración'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          EqSpace.md,
          EqSpace.lg,
          EqSpace.md,
          EqSpace.xl,
        ),
        children: [
          const _Seccion('Apariencia'),
          const _SelectorApariencia(),
          const SizedBox(height: EqSpace.xl),
          const _Seccion('Cuenta'),
          _Cuenta(),
          const SizedBox(height: 12),
          const _EliminarCuenta(),
        ],
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        texto.toUpperCase(),
        style: EqText.caption.copyWith(color: EqColors.acento),
      ),
    );
  }
}

class _SelectorApariencia extends StatelessWidget {
  const _SelectorApariencia();

  static const _opciones = [
    (ThemeMode.light, 'Claro', 'La app se ve clara siempre.'),
    (ThemeMode.dark, 'Oscuro', 'La app se ve oscura siempre.'),
    (
      ThemeMode.system,
      'Automático',
      'Usa el modo claro u oscuro que tenga tu dispositivo.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: Apariencia.modo,
      builder: (context, actual, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, (modo, nombre, _)) in _opciones.indexed) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(
                  child: _OpcionModo(
                    modo: modo,
                    nombre: nombre,
                    elegido: modo == actual,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _opciones.firstWhere((o) => o.$1 == actual).$3,
            style: EqText.bodySm,
          ),
        ],
      ),
    );
  }
}

class _OpcionModo extends StatelessWidget {
  const _OpcionModo({
    required this.modo,
    required this.nombre,
    required this.elegido,
  });

  final ThemeMode modo;
  final String nombre;
  final bool elegido;

  @override
  Widget build(BuildContext context) {
    final miniatura = switch (modo) {
      ThemeMode.light => const _Miniatura(_Paleta.claro),
      ThemeMode.dark => const _Miniatura(_Paleta.oscuro),
      // Mitad clara y mitad oscura, cortadas en diagonal.
      ThemeMode.system => const Stack(
        fit: StackFit.expand,
        children: [
          _Miniatura(_Paleta.claro),
          ClipPath(clipper: _Diagonal(), child: _Miniatura(_Paleta.oscuro)),
        ],
      ),
    };
    return Semantics(
      button: true,
      selected: elegido,
      label: 'Modo $nombre',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => Apariencia.elegir(modo),
        borderRadius: BorderRadius.circular(EqRadius.md + 2),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(EqRadius.md),
                  border: Border.all(
                    color: elegido ? EqColors.primary : EqColors.borderLight,
                    width: 2,
                  ),
                ),
                child: AspectRatio(
                  aspectRatio: 0.72,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(EqRadius.base),
                    child: miniatura,
                  ),
                ),
              ),
              const SizedBox(height: EqSpace.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      elegido
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      key: ValueKey(elegido),
                      size: 18,
                      color: elegido ? EqColors.primary : EqColors.textFaint,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      nombre,
                      overflow: TextOverflow.ellipsis,
                      style: EqText.label.copyWith(
                        fontWeight: elegido ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Colores fijos de cada miniatura: muestran el modo aunque la app esté en el otro.
/// Son los mismos valores de EqColors en claro y en oscuro.
class _Paleta {
  const _Paleta(this.fondo, this.tarjeta, this.borde, this.linea, this.chip);

  final Color fondo;
  final Color tarjeta;
  final Color borde;
  final Color linea;
  final Color chip;

  static const claro = _Paleta(
    Color(0xFFF8FAFC),
    Color(0xFFFFFFFF),
    Color(0xFFE2E8F0),
    Color(0xFFCBD5E1),
    Color(0xFFC1EEC3),
  );
  static const oscuro = _Paleta(
    Color(0xFF0E1411),
    Color(0xFF151C18),
    Color(0xFF2A3530),
    Color(0xFF3D4A3F),
    Color(0xFF1D3D2D),
  );
}

/// La app en pequeño: barra verde, dos tarjetas y la barra de navegación.
class _Miniatura extends StatelessWidget {
  const _Miniatura(this.p);

  final _Paleta p;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: p.fondo,
      child: Column(
        children: [
          Container(
            height: 22,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            decoration: const BoxDecoration(gradient: EqGradients.hero),
            child: Row(
              children: [
                Container(
                  width: 18,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const Spacer(),
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                children: [
                  _tarjeta(0.75),
                  const SizedBox(height: 5),
                  _tarjeta(0.5),
                ],
              ),
            ),
          ),
          Container(
            height: 14,
            decoration: BoxDecoration(
              color: p.tarjeta,
              border: Border(top: BorderSide(color: p.borde)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < 4; i++)
                  Container(
                    width: 8,
                    height: 4,
                    decoration: BoxDecoration(
                      color: i == 0 ? p.chip : p.linea,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tarjeta(double largo) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: p.borde),
      ),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: p.chip,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: largo,
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: p.linea,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Diagonal extends CustomClipper<Path> {
  const _Diagonal();

  @override
  Path getClip(Size s) => Path()
    ..moveTo(s.width, 0)
    ..lineTo(s.width, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(_Diagonal oldClipper) => false;
}

class _Cuenta extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final perfil = Sesion.perfil;
    final nombre = Sesion.nombre;
    return EqCard(
      sombra: false,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: EqColors.acentoFondo,
              shape: BoxShape.circle,
            ),
            child: Text(
              nombre.isEmpty ? '?' : nombre.characters.first.toUpperCase(),
              style: EqText.h4.copyWith(
                color: EqColors.acento,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: EqSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  style: EqText.h4.copyWith(fontWeight: FontWeight.w600),
                ),
                if (perfil != null)
                  Text(
                    '${perfil.usuario} · ${perfil.rol}',
                    style: EqText.bodySm,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Consulta al servidor si la eliminación de cuenta está activa (`GET cuenta/eliminar`).
/// Si el endpoint aún no existe en producción (404/405) o el rol no tiene permiso,
/// mantiene la tarjeta deshabilitada con el aviso de que aún no está disponible.
class _EliminarCuenta extends StatefulWidget {
  const _EliminarCuenta();

  @override
  State<_EliminarCuenta> createState() => _EliminarCuentaState();
}

class _EliminarCuentaState extends State<_EliminarCuenta> {
  EstadoEliminarCuenta _estado = const EstadoEliminarCuenta(disponible: false);

  @override
  void initState() {
    super.initState();
    _verificarDisponibilidad();
  }

  Future<void> _verificarDisponibilidad() async {
    final estado = await Sesion.consultarEliminarCuenta();
    if (!mounted) return;
    setState(() => _estado = estado);
  }

  Future<void> _abrirConfirmacion() async {
    final navegador = Navigator.of(context);
    final mensajero = ScaffoldMessenger.of(context);
    Seguimiento.pantalla('NVERELIMINARCUENTA');
    final resultado = await abrirHoja<_ResultadoEliminar>(
      context,
      _HojaEliminarCuenta(aviso: _estado.aviso),
    );
    if (!mounted || resultado == null) return;
    switch (resultado) {
      case _CuentaEliminada(:final mensaje):
        navegador.pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => const BienvenidaScreen()),
          (_) => false,
        );
        mensajero
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(mensaje)));
      case _EndpointNoDisponible():
        setState(
          () => _estado = const EstadoEliminarCuenta(disponible: false),
        );
        mostrarMensaje(
          context,
          'Esta opción todavía no está disponible en el servidor.',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_estado.disponible) {
      return Semantics(
        enabled: false,
        child: EqCard(
          sombra: false,
          color: EqColors.surfaceLow,
          borde: EqColors.borderFaint,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.delete_outline,
                color: EqColors.errorText.withValues(alpha: 0.45),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Eliminar cuenta',
                      style: EqText.label.copyWith(
                        color: EqColors.textFaint,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Todavía no está disponible en la app. Puedes eliminarla '
                      'desde web.equilibra.ec, en Gestión de usuario.',
                      style: EqText.bodySm,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return EqCard(
      sombra: false,
      borde: EqColors.error.withValues(alpha: 0.35),
      onTap: _abrirConfirmacion,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.delete_outline, color: EqColors.errorText),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Eliminar cuenta',
                  style: EqText.label.copyWith(
                    color: EqColors.errorText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Borra tu cuenta y tus datos de forma permanente.',
                  style: EqText.bodySm,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: EqColors.textFaint),
        ],
      ),
    );
  }
}

sealed class _ResultadoEliminar {
  const _ResultadoEliminar();
}

final class _CuentaEliminada extends _ResultadoEliminar {
  const _CuentaEliminada(this.mensaje);
  final String mensaje;
}

final class _EndpointNoDisponible extends _ResultadoEliminar {
  const _EndpointNoDisponible();
}

class _HojaEliminarCuenta extends StatefulWidget {
  const _HojaEliminarCuenta({required this.aviso});

  final String aviso;

  @override
  State<_HojaEliminarCuenta> createState() => _HojaEliminarCuentaState();
}

class _HojaEliminarCuentaState extends State<_HojaEliminarCuenta> {
  static const _seElimina = [
    (Icons.badge_outlined, 'Tus datos personales y antropométricos'),
    (Icons.fact_check_outlined, 'Evaluaciones, objetivos y gasto calórico'),
    (Icons.restaurant_outlined, 'Dietas, ingestas, costos y despensa'),
    (Icons.forum_outlined, 'Mensajes del chat y tus citas'),
    (Icons.photo_library_outlined, 'Los archivos de tu galería'),
    (Icons.key_outlined, 'Tu acceso a Equilibra (usuario y contraseña)'),
  ];

  static const _seConserva = [
    (Icons.bar_chart_outlined, 'Estadísticas de uso del sistema, sin datos clínicos'),
    (Icons.public_outlined, 'Registro de accesos por dirección IP, con fines estadísticos'),
  ];

  var _acepto = false;
  var _eliminando = false;
  String? _error;

  Future<void> _confirmarYEliminar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar tu cuenta y todos tus datos?'),
        content: const Text(
          'Esta acción es permanente y no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: EqColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sí, eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;

    setState(() {
      _eliminando = true;
      _error = null;
    });
    try {
      final mensaje = await Sesion.eliminarCuenta();
      if (!mounted) return;
      Navigator.of(context).pop(_CuentaEliminada(mensaje));
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.estado == 404 || e.estado == 405) {
        Navigator.of(context).pop(const _EndpointNoDisponible());
        return;
      }
      setState(() {
        _eliminando = false;
        _error = e.detalle;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_eliminando,
      child: HojaInferior(
        titulo: 'Eliminar mi cuenta',
        subtitulo: 'Esta acción es permanente y no se puede deshacer.',
        pie: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[
              Text(
                _error!,
                style: EqText.bodySm.copyWith(color: EqColors.errorText),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: EqSpace.sm),
            ],
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: EqColors.error,
                foregroundColor: Colors.white,
              ),
              onPressed: _acepto && !_eliminando ? _confirmarYEliminar : null,
              icon: _eliminando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.delete_forever_outlined),
              label: Text(_eliminando ? 'Eliminando...' : 'Eliminar mi cuenta'),
            ),
          ],
        ),
        child: ListView(
          padding: const EdgeInsets.all(EqSpace.md),
          children: [
            _BloqueDetalle(
              titulo: 'Se eliminará',
              iconoTitulo: Icons.delete_outline,
              colorTitulo: EqColors.errorText,
              fondo: EqColors.errorBg,
              borde: EqColors.error.withValues(alpha: 0.25),
              items: _seElimina,
            ),
            const SizedBox(height: 12),
            _BloqueDetalle(
              titulo: 'Se conserva',
              iconoTitulo: Icons.shield_outlined,
              colorTitulo: EqColors.acento,
              fondo: EqColors.surfaceLow,
              borde: EqColors.borderLight,
              items: _seConserva,
              nota:
                  'Tu nombre de usuario queda libre y podrás registrarte de '
                  'nuevo como una cuenta nueva, sin tus datos anteriores.',
            ),
            if (widget.aviso.isNotEmpty) ...[
              const SizedBox(height: 12),
              EqCard(
                sombra: false,
                color: EqColors.surfaceLow,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 18,
                          color: EqColors.acento,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Antes de continuar',
                          style: EqText.label.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(widget.aviso, style: EqText.bodySm),
                  ],
                ),
              ),
            ],
            const SizedBox(height: EqSpace.md),
            InkWell(
              onTap: _eliminando
                  ? null
                  : () => setState(() => _acepto = !_acepto),
              borderRadius: BorderRadius.circular(EqRadius.base),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _acepto,
                      activeColor: EqColors.error,
                      onChanged: _eliminando
                          ? null
                          : (v) => setState(() => _acepto = v ?? false),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          'Entiendo que mi cuenta y mis datos se eliminarán para siempre.',
                          style: EqText.label,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BloqueDetalle extends StatelessWidget {
  const _BloqueDetalle({
    required this.titulo,
    required this.iconoTitulo,
    required this.colorTitulo,
    required this.fondo,
    required this.borde,
    required this.items,
    this.nota,
  });

  final String titulo;
  final IconData iconoTitulo;
  final Color colorTitulo;
  final Color fondo;
  final Color borde;
  final List<(IconData, String)> items;
  final String? nota;

  @override
  Widget build(BuildContext context) {
    return EqCard(
      sombra: false,
      color: fondo,
      borde: borde,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(iconoTitulo, size: 18, color: colorTitulo),
              const SizedBox(width: 8),
              Text(
                titulo,
                style: EqText.label.copyWith(
                  color: colorTitulo,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final (i, (icono, texto)) in items.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icono, size: 16, color: EqColors.textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    texto,
                    style: EqText.bodySm.copyWith(color: EqColors.onSurface),
                  ),
                ),
              ],
            ),
          ],
          if (nota != null) ...[
            const SizedBox(height: 10),
            Text(nota!, style: EqText.bodySm),
          ],
        ],
      ),
    );
  }
}
