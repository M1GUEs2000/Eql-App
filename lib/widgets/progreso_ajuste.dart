import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/analisis.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../theme/eq_tokens.dart';
import 'analisis_nutricional.dart' show colorPorcentaje;

/// Operaciones que corren en segundo plano en el servidor.
enum TipoAjuste {
  automatico('aa'),
  dietaAjustada('da');

  const TipoAjuste(this.codigo);
  final String codigo;
}

/// Muestra un diálogo mientras consulta GET ajuste/estado cada pocos segundos.
/// Devuelve el resultado al completar, null si se canceló; lanza [ApiError] si
/// el servidor responde ERROR.
///
/// Es un solo diálogo de principio a fin: al completarse el ajuste llama a
/// [alCompletar] (aplicar los cambios, traer el análisis final...) sin cerrarse y,
/// si devuelve el análisis de la dieta resultante, anima el círculo y los 4
/// nutrientes más bajos hasta sus valores finales; se cierra con "Listo".
/// Si [alCompletar] devuelve null el diálogo se cierra directamente.
///
/// [iniciar] es la llamada que arranca el ajuste en el servidor: corre ya con
/// el diálogo abierto, para que aparezca al instante y no tras la respuesta.
Future<Json?> esperarAjuste(
  BuildContext context, {
  required TipoAjuste tipo,
  required String fecha,
  double? satisfaccionInicial,
  List<Nutriente>? nutrientesIniciales,
  Future<void> Function()? iniciar,
  Future<AnalisisNutricional?> Function(Json resultado)? alCompletar,
}) async {
  final resultado = await showDialog<_Fin>(
    context: context,
    // Tocar fuera o "atrás" pasa por el PopScope del diálogo: con la dieta ya
    // optimizada equivale a "Listo"; mientras corre no hace nada.
    barrierDismissible: true,
    builder: (_) => _Progreso(
      tipo: tipo,
      fecha: fecha,
      inicial: satisfaccionInicial,
      nutrientes: nutrientesIniciales ?? const [],
      iniciar: iniciar,
      alCompletar: alCompletar,
    ),
  );
  return switch (resultado) {
    _Completado(:final datos) => datos,
    _Fallo(:final error) => throw error,
    _ => null,
  };
}

sealed class _Fin {}

class _Completado extends _Fin {
  _Completado(this.datos);
  final Json datos;
}

class _Fallo extends _Fin {
  _Fallo(this.error);
  final ApiError error;
}

class _Progreso extends StatefulWidget {
  const _Progreso({
    required this.tipo,
    required this.fecha,
    this.inicial,
    this.nutrientes = const [],
    this.iniciar,
    this.alCompletar,
  });

  final TipoAjuste tipo;
  final String fecha;
  final Future<void> Function()? iniciar;
  final Future<AnalisisNutricional?> Function(Json resultado)? alCompletar;

  /// Los nutrientes de la dieta antes de optimizar (se muestran los más bajos).
  final List<Nutriente> nutrientes;

  /// Satisfacción de la dieta antes de empezar; el círculo arranca ahí.
  final double? inicial;

  @override
  State<_Progreso> createState() => _ProgresoState();
}

enum _Fase { iniciando, corriendo, aplicando, listo }

class _ProgresoState extends State<_Progreso> {
  Timer? _temporizador;
  var _mensaje = 'Equilibra está ajustando la dieta. Puede tardar un poco.';
  var _cancelando = false;
  late var _fase = widget.iniciar == null ? _Fase.corriendo : _Fase.iniciando;

  /// Ya se pidió cerrar el diálogo. Un segundo pop (doble toque en "Listo",
  /// cancelar justo al terminar, dos respuestas a la vez) sacaría la pantalla
  /// de abajo y dejaría la app en negro: todo cierre pasa por [_cerrar].
  var _cerrado = false;

  /// Análisis de la dieta ya optimizada y resultado del ajuste, en la fase [_Fase.listo].
  AnalisisNutricional? _despues;
  Json _datos = const {};

  /// Satisfacción del último paso (GET ajuste/estado → porcentaje).
  late double? _pct = widget.inicial;
  double? _pctAnterior;

  /// % cualitativo de cada nutriente en el último paso (GET ajuste/estado →
  /// nutrientes), por nombreCampo. Vacío si el servidor aún no lo manda: las
  /// barras usan entonces la simulación.
  var _enCurso = const <String, double>{};

  @override
  void initState() {
    super.initState();
    _arrancar();
  }

  Future<void> _arrancar() async {
    if (widget.iniciar case final iniciar?) {
      try {
        await iniciar();
      } on ApiError catch (e) {
        if (mounted) _cerrar(_Fallo(e));
        return;
      }
      if (!mounted || _cerrado) return;
      setState(() => _fase = _Fase.corriendo);
    }
    _programar();
  }

  /// La próxima consulta sale 2 s después de que responde la anterior, nunca
  /// encima: con el servidor lento dos respuestas juntas cerraban dos veces.
  void _programar() {
    _temporizador?.cancel();
    if (_cerrado || _fase != _Fase.corriendo) return;
    _temporizador = Timer(const Duration(seconds: 2), _consultar);
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    super.dispose();
  }

  Future<void> _consultar() async {
    try {
      final estado = await Api.get('ajuste/estado', {
        'tipo': widget.tipo.codigo,
        'fecha': widget.fecha,
      }) as Json;
      if (!mounted || _cerrado || _fase != _Fase.corriendo) return;
      switch (estado['estado']) {
        case 'COMPLETADO':
          _completar((estado['resultado'] as Json?) ?? const {});
        case 'ERROR':
          _cerrar(
            _Fallo(
              ApiError(
                estado['mensaje'] as String? ??
                    'El ajuste no se pudo completar.',
              ),
            ),
          );
        case 'NO_ENCONTRADO':
          _cerrar(
            _Fallo(
              const ApiError(
                'El servidor ya no tiene el resultado del ajuste. Recargue la dieta.',
              ),
            ),
          );
        default:
          setState(() {
            if (estado['mensaje'] case final String m when m.isNotEmpty) {
              _mensaje = m;
            }
            if (estado['porcentaje'] case final num p
                when p.toDouble() != _pct) {
              _pctAnterior = _pct;
              _pct = p.toDouble();
            }
            if (estado['nutrientes'] case final List lista
                when lista.isNotEmpty) {
              _enCurso = {
                for (final n in lista.whereType<Json>())
                  if (n['nombreCampo'] case final String campo)
                    campo: numero(n['cualitativo']),
              };
            }
          });
          _programar();
      }
    } on ApiError catch (e) {
      if (mounted) _cerrar(_Fallo(e));
    }
  }

  /// El ajuste terminó: sin cerrar el diálogo, deja que quien llama aplique los
  /// cambios y trae el análisis final para animar el resultado aquí mismo.
  Future<void> _completar(Json datos) async {
    _temporizador?.cancel();
    if (_cerrado || _fase != _Fase.corriendo) return;
    final alCompletar = widget.alCompletar;
    if (alCompletar == null) return _cerrar(_Completado(datos));
    setState(() {
      _fase = _Fase.aplicando;
      _mensaje = 'Aplicando los cambios a tu dieta...';
    });
    try {
      final despues = await alCompletar(datos);
      if (!mounted || _cerrado) return;
      if (despues == null) return _cerrar(_Completado(datos));
      setState(() {
        _fase = _Fase.listo;
        _datos = datos;
        _despues = despues;
        _mensaje = 'Así mejoró tu dieta.';
        _pctAnterior = widget.inicial ?? _pct;
        _pct = despues.satisfaccion;
      });
    } on ApiError catch (e) {
      if (mounted) _cerrar(_Fallo(e));
    }
  }

  void _cerrar(_Fin fin) {
    _temporizador?.cancel();
    if (_cerrado || !mounted) return;
    _cerrado = true;
    Navigator.of(context).pop(fin);
  }

  Future<void> _cancelar() async {
    _temporizador?.cancel();
    setState(() => _cancelando = true);
    try {
      await Api.post('ajuste/automatico/cancelar', {'fecha': widget.fecha});
    } on ApiError {
      // Si ya terminó, igual se cierra como cancelado.
    }
    _cerrar(_Cancelado());
  }

  /// Cuánto de la brecha de satisfacción ya se cerró (0..1). Mueve los nutrientes
  /// simulados al mismo ritmo que el círculo.
  double get _avance {
    final ini = widget.inicial;
    final p = _pct;
    if (ini == null || p == null || ini >= 100) return 0;
    return ((p - ini) / (100 - ini)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final listo = _fase == _Fase.listo;
    final hayBoton =
        listo ||
        (_fase == _Fase.corriendo && widget.tipo == TipoAjuste.automatico);
    // Cerrar sin tocar "Listo" (atrás, tocar fuera) también conserva la dieta
    // optimizada: los cambios ya se aplicaron y quien llama debe recargarla.
    // Mientras corre o se aplica, el diálogo no se cierra así (para cancelar
    // está el botón).
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _fase == _Fase.listo) _cerrar(_Completado(_datos));
      },
      child: AlertDialog(
        title: Text(listo ? 'Dieta optimizada' : 'Optimizando'),
        // Todo mide lo mismo en cada fase para que el diálogo no cambie de tamaño:
        // ancho fijo, mensaje en una caja de alto fijo y botón que solo se oculta.
        content: SizedBox(
          width: 300,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _CirculoSatisfaccion(
                  pct: _pct,
                  anterior: _pctAnterior,
                  girando: !listo,
                ),
                const SizedBox(height: EqSpace.md),
                SizedBox(
                  height: 60,
                  child: Center(
                    child: Text(
                      _mensaje,
                      style: EqText.bodySm,
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (widget.nutrientes.isNotEmpty) ...[
                  const SizedBox(height: EqSpace.md),
                  _ListaPeores(
                    nutrientes: widget.nutrientes,
                    despues: _despues,
                    avance: _avance,
                    enCurso: _enCurso,
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          Visibility(
            visible: hayBoton,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: TextButton(
              onPressed: listo
                  ? () => _cerrar(_Completado(_datos))
                  : _cancelando
                  ? null
                  : _cancelar,
              child: Text(listo ? 'Listo' : 'Cancelar'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cancelado extends _Fin {}

/// Anillo con la satisfacción general que sube o baja en cada paso del ajuste.
/// Mientras [girando] un aro exterior da vueltas alrededor, como el pastel de
/// satisfacción "cargando"; al terminar el aro se desvanece.
/// Sin porcentaje todavía (o si el servidor no lo manda) solo gira el aro.
class _CirculoSatisfaccion extends StatelessWidget {
  const _CirculoSatisfaccion({
    required this.pct,
    required this.anterior,
    required this.girando,
  });

  final double? pct;
  final double? anterior;
  final bool girando;

  static const _tamano = 128.0;
  static const _aro = 148.0;

  @override
  Widget build(BuildContext context) {
    final p = pct;
    final reducir = MediaQuery.disableAnimationsOf(context);
    final aro = Positioned.fill(
      child: AnimatedOpacity(
        opacity: girando ? 1 : 0,
        duration: reducir ? Duration.zero : const Duration(milliseconds: 400),
        child: CircularProgressIndicator(
          strokeWidth: 4,
          strokeCap: StrokeCap.round,
          color: EqColors.primary,
        ),
      ),
    );
    if (p == null) {
      return SizedBox.square(
        dimension: _aro,
        child: Stack(alignment: Alignment.center, children: [aro]),
      );
    }
    final a = anterior;
    final sube = a != null && p > a;
    final baja = a != null && p < a;
    return Semantics(
      liveRegion: true,
      label: 'Satisfacción general ${fmtNum(p, 1)} %',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: p),
        duration: reducir ? Duration.zero : const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, valor, _) {
          final color = colorPorcentaje(valor);
          return SizedBox.square(
            dimension: _aro,
            child: Stack(
              alignment: Alignment.center,
              children: [
                aro,
                SizedBox.square(
                  dimension: _tamano,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: CircularProgressIndicator(
                          value: (valor / 100).clamp(0.0, 1.0),
                          strokeWidth: 10,
                          strokeCap: StrokeCap.round,
                          color: color,
                          backgroundColor: color.withValues(alpha: 0.15),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${fmtNum(valor, 1)} %',
                            style: EqText.h3.copyWith(color: color),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (sube || baja)
                                Icon(
                                  sube
                                      ? Icons.arrow_upward
                                      : Icons.arrow_downward,
                                  size: 14,
                                  color: sube
                                      ? EqColors.successText
                                      : EqColors.errorText,
                                ),
                              Text(
                                'Satisfacción',
                                style: EqText.caption.copyWith(
                                  letterSpacing: 0,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Los nutrientes más bajos **en cada momento** del ajuste, el peor arriba.
/// Se ordenan todos los nutrientes por su valor actual y se muestran los
/// [_cuantos] primeros: al mejorar uno baja de posición (o sale y entra otro),
/// deslizándose a su nuevo lugar.
///
/// Valor actual: con [despues], el real final; si el servidor manda el último
/// paso ([enCurso]), ese (los que no vengan siguen en su valor inicial); si no
/// manda nada (versión anterior de la API), una **simulación** según [avance].
class _ListaPeores extends StatelessWidget {
  const _ListaPeores({
    required this.nutrientes,
    this.despues,
    this.avance = 0,
    this.enCurso = const {},
  });

  /// Todos los nutrientes de la dieta antes de optimizar.
  final List<Nutriente> nutrientes;
  final AnalisisNutricional? despues;
  final double avance;
  final Map<String, double> enCurso;

  static const _cuantos = 4;
  static const _fila = 36.0;

  /// Simulación: el nutriente cierra la misma fracción de su brecha al 100 %
  /// que la satisfacción, con un 15 % de margen para que el valor real final
  /// no quede muy por debajo de lo que se vio subir.
  double _simulado(double antes) =>
      antes + math.max(0, 100 - antes) * avance * 0.85;

  double _actual(Nutriente n) {
    final d = despues;
    if (d != null) {
      return d.nutrientes
              .where((x) => x.campo == n.campo)
              .firstOrNull
              ?.cualitativo ??
          n.cualitativo;
    }
    if (enCurso.isEmpty) return _simulado(n.cualitativo);
    return enCurso[n.campo] ?? n.cualitativo;
  }

  @override
  Widget build(BuildContext context) {
    final valores = {for (final n in nutrientes) n: _actual(n)};
    final orden = [...nutrientes]
      ..sort((a, b) {
        final c = valores[a]!.compareTo(valores[b]!);
        return c != 0 ? c : a.campo.compareTo(b.campo);
      });
    final visibles = math.min(_cuantos, orden.length);
    final duracion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 500);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Nutrientes más bajos',
          style: EqText.label.copyWith(fontWeight: FontWeight.w600),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: EqSpace.sm),
        // Todas las filas viven en el Stack (con su key) para que, al cambiar de
        // puesto, se deslicen en vez de saltar; las que pasan del 4.º puesto
        // quedan debajo, recortadas y transparentes.
        ClipRect(
          child: SizedBox(
            height: visibles * _fila,
            child: Stack(
              children: [
                for (final (i, n) in orden.indexed)
                  AnimatedPositioned(
                    key: ValueKey('${n.campo}|${n.nombre}'),
                    duration: duracion,
                    curve: Curves.easeInOutCubic,
                    top: i * _fila,
                    left: 0,
                    right: 0,
                    height: _fila,
                    child: ExcludeSemantics(
                      excluding: i >= _cuantos,
                      child: AnimatedOpacity(
                        opacity: i < _cuantos ? 1 : 0,
                        duration: duracion,
                        child: _BarraNutriente(
                          nombre: n.nombre,
                          antes: n.cualitativo,
                          meta: valores[n]!,
                          final_: despues != null,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BarraNutriente extends StatelessWidget {
  const _BarraNutriente({
    required this.nombre,
    required this.antes,
    required this.meta,
    required this.final_,
  });

  final String nombre;
  final double antes;

  /// Valor al que anima la barra (actual o final).
  final double meta;

  /// [meta] es el valor real final: se muestra la diferencia con [antes].
  final bool final_;

  @override
  Widget build(BuildContext context) {
    final delta = final_ ? meta - antes : 0.0;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: meta),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, valor, _) {
        final color = colorPorcentaje(valor);
        return Semantics(
          label: '$nombre ${fmtNum(meta, 1)} %',
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      nombre,
                      style: EqText.caption.copyWith(letterSpacing: 0),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (final_ && delta.abs() >= 0.05) ...[
                    Icon(
                      delta > 0 ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 12,
                      color: delta > 0
                          ? EqColors.successText
                          : EqColors.errorText,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '${fmtNum(delta.abs(), 1)}  ',
                      style: EqText.caption.copyWith(
                        letterSpacing: 0,
                        color: delta > 0
                            ? EqColors.successText
                            : EqColors.errorText,
                      ),
                    ),
                  ],
                  Text(
                    '${fmtNum(valor, 1)} %',
                    style: EqText.label.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: (valor / 100).clamp(0.0, 1.0),
                  minHeight: 6,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.15),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
