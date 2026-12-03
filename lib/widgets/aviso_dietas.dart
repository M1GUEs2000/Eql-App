import 'dart:async';

import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/models.dart';
import '../theme/eq_tokens.dart';
import 'analisis_nutricional.dart' show colorPorcentaje;

/// Por debajo de este % de satisfacción una dieta cuenta como sin optimizar.
const umbralOptimizada = 95.0;

/// Cuántas dietas (las más recientes) se revisan al abrir la app.
const _maxRevisadas = 10;

typedef DietaSinOptimizar = ({String fecha, double satisfaccion});

/// Las dietas recientes con satisfacción por debajo de [umbralOptimizada],
/// de la más reciente a la más antigua. Usa GET ingesta/objetivos, que da la
/// satisfacción sin gastar cupo de análisis. Una dieta que falla o llega en 0
/// (sin datos) se omite.
Future<List<DietaSinOptimizar>> buscarDietasSinOptimizar() async {
  final ingesta = Ingesta.desdeJson(await Api.get('ingesta') as Json);
  final fechas = [for (final d in ingesta.dietas) d.fecha]
    ..sort((a, b) => b.compareTo(a));
  final revisadas = await Future.wait([
    for (final fecha in fechas.take(_maxRevisadas))
      Api.get('ingesta/objetivos', {'fecha': fecha})
          .then<DietaSinOptimizar?>(
            (datos) => (
              fecha: fecha,
              satisfaccion: ObjetivosDia.desdeJson(datos as Json).satisfaccion,
            ),
          )
          .catchError((Object _) => null),
  ]);
  return [
    for (final d in revisadas)
      if (d != null && d.satisfaccion > 0 && d.satisfaccion < umbralOptimizada)
        d,
  ];
}

/// "2026/12/01" → "Dieta del lunes 1 dic."
String nombreDieta(String fecha) {
  const dias = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];
  const meses = [
    'ene.',
    'feb.',
    'mar.',
    'abr.',
    'may.',
    'jun.',
    'jul.',
    'ago.',
    'sep.',
    'oct.',
    'nov.',
    'dic.',
  ];
  final d = leerFechaApi(fecha);
  if (d == null) return 'Dieta del ${fechaVista(fecha)}';
  return 'Dieta del ${dias[d.weekday - 1]} ${d.day} ${meses[d.month - 1]}';
}

/// Notificación que baja desde arriba: "Tienes dietas sin optimizar". Se va
/// sola a los pocos segundos o deslizándola hacia arriba. Al tocarla abre la
/// hoja para elegir una dieta y llama a [onOptimizar] con su fecha.
void mostrarAvisoDietas(
  BuildContext context,
  List<DietaSinOptimizar> dietas, {
  required void Function(String fecha) onOptimizar,
}) {
  final overlay = Overlay.of(context);
  late final OverlayEntry entrada;
  entrada = OverlayEntry(
    builder: (_) => _Aviso(
      alCerrar: entrada.remove,
      alTocar: () async {
        // Si mientras tanto se abrió otra pantalla, la hoja quedaría debajo.
        if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) {
          return;
        }
        final fecha = await _elegirDieta(context, dietas);
        if (fecha != null) onOptimizar(fecha);
      },
    ),
  );
  overlay.insert(entrada);
}

class _Aviso extends StatefulWidget {
  const _Aviso({required this.alCerrar, required this.alTocar});

  final VoidCallback alCerrar;
  final VoidCallback alTocar;

  @override
  State<_Aviso> createState() => _AvisoState();
}

class _AvisoState extends State<_Aviso> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this);
  late final _bajada = CurvedAnimation(
    parent: _anim,
    curve: Curves.easeOutBack,
    reverseCurve: Curves.easeIn,
  );
  Timer? _temporizador;
  var _cerrando = false;

  @override
  void initState() {
    super.initState();
    _temporizador = Timer(const Duration(seconds: 6), _cerrar);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Con animaciones reducidas aparece y se va sin deslizarse.
    final quieta = MediaQuery.disableAnimationsOf(context);
    _anim.duration = _anim.reverseDuration = quieta
        ? Duration.zero
        : const Duration(milliseconds: 450);
    if (_anim.isDismissed && !_cerrando) _anim.forward();
  }

  Future<void> _cerrar() async {
    if (_cerrando) return;
    _cerrando = true;
    _temporizador?.cancel();
    if (mounted) await _anim.reverse();
    widget.alCerrar();
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    _bajada.dispose();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.paddingOf(context).top + EqSpace.sm,
      left: EqSpace.md - 6,
      right: EqSpace.md - 6,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, -1.6),
          end: Offset.zero,
        ).animate(_bajada),
        child: GestureDetector(
          onVerticalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) < 0) _cerrar();
          },
          child: _tarjeta(),
        ),
      ),
    );
  }

  Widget _tarjeta() {
    final forma = BorderRadius.circular(EqRadius.lg + 2);
    return Semantics(
      button: true,
      liveRegion: true,
      label: 'Tienes dietas sin optimizar. Toca para optimizarlas',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: forma,
          // Mismo degradado que el botón "Optimizar": lleva a la misma acción.
          gradient: SweepGradient(
            colors: [
              EqColors.primaryDark,
              EqColors.primary,
              EqColors.primarySoft,
              EqColors.primaryLight,
              EqColors.primaryDark,
            ],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x47003D28),
              offset: Offset(0, 10),
              blurRadius: 28,
            ),
          ],
        ),
        child: Material(
          color: EqColors.surface,
          borderRadius: BorderRadius.circular(EqRadius.lg),
          child: InkWell(
            borderRadius: BorderRadius.circular(EqRadius.lg),
            onTap: () {
              _cerrar();
              widget.alTocar();
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: EqColors.acentoFondo,
                      borderRadius: BorderRadius.circular(EqRadius.md),
                    ),
                    child: Icon(
                      Icons.auto_awesome,
                      size: 20,
                      color: EqColors.acento,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tienes dietas sin optimizar',
                          style: EqText.h4.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '¿Deseas optimizarlas? Toca aquí.',
                          style: EqText.bodySm.copyWith(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hoja para elegir una sola dieta. Devuelve su fecha, o null si se cerró.
Future<String?> _elegirDieta(
  BuildContext context,
  List<DietaSinOptimizar> dietas,
) {
  var elegida = dietas.first.fecha;
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setHoja) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            EqSpace.md,
            12,
            EqSpace.md,
            EqSpace.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: EqColors.borderLight,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: EqSpace.md),
              Text('Dietas sin optimizar', style: EqText.h3),
              Text('Elige la que quieres optimizar.', style: EqText.bodySm),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final d in dietas)
                        _OpcionDieta(
                          dieta: d,
                          marcada: d.fecha == elegida,
                          onTap: () => setHoja(() => elegida = d.fecha),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: EqSpace.xs),
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, elegida),
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: const Text('Optimizar esta dieta'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _OpcionDieta extends StatelessWidget {
  const _OpcionDieta({
    required this.dieta,
    required this.marcada,
    required this.onTap,
  });

  final DietaSinOptimizar dieta;
  final bool marcada;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pct = dieta.satisfaccion;
    final forma = BorderRadius.circular(EqRadius.md);
    return Padding(
      padding: const EdgeInsets.only(bottom: EqSpace.sm),
      child: Semantics(
        selected: marcada,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: marcada
              ? EqColors.acentoFondo.withValues(alpha: 0.35)
              : EqColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: forma,
            side: BorderSide(
              color: marcada ? EqColors.primary : EqColors.borderLight,
              width: marcada ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: forma,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    marcada
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: marcada ? EqColors.primary : EqColors.textFaint,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(nombreDieta(dieta.fecha), style: EqText.label),
                  ),
                  SizedBox.square(
                    dimension: 38,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: (pct / 100).clamp(0, 1).toDouble(),
                          strokeWidth: 4,
                          strokeCap: StrokeCap.round,
                          color: colorPorcentaje(pct),
                          backgroundColor: EqColors.surfaceContainer,
                        ),
                        Center(
                          child: Text(
                            '${pct.floor()}',
                            style: EqText.caption.copyWith(
                              color: EqColors.onSurface,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
