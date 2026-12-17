import 'campo_opciones.dart';
import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/cambios.dart';
import '../data/models.dart';
import '../data/seguimiento.dart';
import '../theme/eq_tokens.dart';
import 'eq_basicos.dart';
import 'hoja_inferior.dart';

/// Cantidad que se agrega de un alimento. unidad null = la porción base que
/// elige el servidor al agregar.
typedef Porcion = ({double cantidad, String? unidad});

const Porcion porcionBase = (cantidad: 1.0, unidad: null);

/// Texto corto de una porción que no es la base, para mostrarla en listas.
String? textoPorcion(Porcion p) {
  if (p == porcionBase) return null;
  final unidad = p.unidad;
  if (unidad == null) {
    return '${fmtNum(p.cantidad)} ${p.cantidad == 1 ? 'porción' : 'porciones'}';
  }
  return '${fmtNum(p.cantidad)} × $unidad';
}

/// El alimento quedó en la dieta pero con 1 porción base: el ajuste falló.
class AgregadoSinAjuste extends ApiError {
  AgregadoSinAjuste(ApiError causa)
    : super('Se agregó, pero no se pudo ajustar la cantidad: ${causa.detalle}');
}

/// Agrega el alimento a una comida. La API agrega siempre 1 porción base; si
/// se pidió otra cantidad o unidad, se ajusta el registro recién creado con el
/// PUT de edición. Si ese ajuste falla lanza [AgregadoSinAjuste].
Future<void> agregarAlimento(
  AlimentoBusqueda alimento, {
  required String comida,
  required String fecha,
  Porcion porcion = porcionBase,
}) async {
  final datos = await Api.post('ingesta/alimentos', {
    'codigo': alimento.codigo,
    'tipo': alimento.tipoIngesta,
    'comida': comida,
    'fecha': fecha,
  });
  if (porcion == porcionBase) return;
  final nuevo = (datos as Json?)?['ingestaDiaria'] as Json?;
  final id = nuevo?['id'] as int?;
  try {
    if (id == null) {
      throw const ApiError('quedó con 1 porción; cámbiala desde la dieta.');
    }
    final unidad = porcion.unidad;
    await Api.put('ingesta/alimentos/$id', {
      'fecha': fecha,
      if (unidad == null) ...{
        // En porciones base: N porciones = N veces lo que creó el servidor.
        'accion': 'ActualizarCantidad',
        'cantidad': porcion.cantidad * numero(nuevo?['cantidad'] ?? 1),
      } else ...{
        'accion': 'ActualizarCantidadYUnidad',
        'cantidad': porcion.cantidad,
        'unidad': unidad,
      },
    });
  } on ApiError catch (e) {
    throw AgregadoSinAjuste(e);
  }
}

/// Ficha del alimento. Con [conAgregar] muestra "Agregar", que abre una hoja
/// para elegir la dieta y la comida (POST ingesta/alimentos).
Future<void> mostrarDetalleAlimento(
  BuildContext context,
  AlimentoBusqueda alimento, {
  bool conAgregar = true,
}) {
  Seguimiento.pantalla('VERNUTRIENTES', detalle: alimento.descripcion);
  return abrirHoja<void>(
    context,
    _DetalleAlimento(alimento, conAgregar: conAgregar),
  );
}

/// Ficha del alimento con cantidad y unidad, para elegir cuánto agregar desde
/// la dieta. Devuelve la porción elegida, o null si se cerró sin elegir.
Future<Porcion?> elegirPorcion(
  BuildContext context,
  AlimentoBusqueda alimento, {
  Porcion? inicial,
}) {
  Seguimiento.pantalla('VERNUTRIENTES', detalle: alimento.descripcion);
  return abrirHoja<Porcion>(
    context,
    _DetalleAlimento(alimento, elegir: true, inicial: inicial),
  );
}

String _gramos(double g) => '${fmtNum(g, 1)} g';

class _DetalleAlimento extends StatefulWidget {
  const _DetalleAlimento(
    this.alimento, {
    this.conAgregar = false,
    this.elegir = false,
    this.inicial,
  });

  final AlimentoBusqueda alimento;
  final bool conAgregar;

  /// Muestra cantidad y unidad y devuelve la porción al cerrar.
  final bool elegir;
  final Porcion? inicial;

  @override
  State<_DetalleAlimento> createState() => _DetalleAlimentoState();
}

class _DetalleAlimentoState extends State<_DetalleAlimento> {
  late Porcion? _porcion = widget.inicial ?? porcionBase;

  Future<void> _agregar() async {
    final alimento = widget.alimento;
    final destino = await abrirHoja<_Destino>(
      context,
      _DialogoAgregar(alimento),
    );
    if (destino == null || !mounted) return;
    final mensajero = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    mensajero.showSnackBar(
      SnackBar(
        content: Text(
          '${alimento.descripcion} agregado a ${destino.comida} (${destino.dieta})',
        ),
      ),
    );
  }

  Widget? _pie() {
    if (widget.elegir) {
      final porcion = _porcion;
      return PieFormulario(
        texto: widget.inicial == null ? 'Seleccionar' : 'Actualizar',
        onPressed: porcion == null
            ? null
            : () => Navigator.of(context).pop<Porcion>(porcion),
      );
    }
    if (widget.conAgregar) {
      return PieFormulario(texto: 'Agregar', onPressed: _agregar);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.alimento;
    return HojaInferior(
      titulo: a.descripcion,
      subtitulo: '${a.nombreTipo} · valores por porción',
      pie: _pie(),
      child: ListView(
        padding: const EdgeInsets.all(EqSpace.lg),
        children: [
          EqCard(
            sombra: false,
            color: EqColors.primary.withValues(alpha: 0.08),
            borde: EqColors.primary.withValues(alpha: 0.3),
            child: Row(
              children: [
                Icon(Icons.bolt, color: EqColors.primary),
                const SizedBox(width: EqSpace.sm),
                Text('Energía', style: EqText.label),
                const Spacer(),
                Text(
                  '${a.kcal.round()} kcal',
                  style: EqText.h3.copyWith(color: EqColors.acento),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Macro(
                  icono: Icons.egg_alt_outlined,
                  nombre: 'Proteínas',
                  valor: _gramos(a.proteinas),
                  color: EqColors.indigo,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Macro(
                  icono: Icons.bakery_dining_outlined,
                  nombre: 'Carbohidratos',
                  valor: _gramos(a.carbohidratos),
                  color: EqColors.warningText,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Macro(
                  icono: Icons.water_drop_outlined,
                  nombre: 'Grasas',
                  valor: _gramos(a.grasa),
                  color: EqColors.primary,
                ),
              ),
            ],
          ),
          if (widget.elegir) ...[
            const SizedBox(height: EqSpace.lg),
            _CamposPorcion(
              alimento: a,
              inicial: widget.inicial,
              onChanged: (p) => setState(() => _porcion = p),
            ),
          ],
        ],
      ),
    );
  }
}

/// Cantidad y unidad de un alimento, con su equivalencia debajo. Avisa cada
/// cambio con la porción, o null si la cantidad no es válida.
class _CamposPorcion extends StatefulWidget {
  const _CamposPorcion({
    required this.alimento,
    required this.onChanged,
    this.inicial,
    this.habilitado = true,
    this.aviso,
  });

  final AlimentoBusqueda alimento;
  final ValueChanged<Porcion?> onChanged;
  final Porcion? inicial;
  final bool habilitado;

  /// Reemplaza la equivalencia, p. ej. el bloqueo de la dieta.
  final String? aviso;

  @override
  State<_CamposPorcion> createState() => _CamposPorcionState();
}

class _CamposPorcionState extends State<_CamposPorcion> {
  late final _cantidad = TextEditingController(
    text: fmtNum(widget.inicial?.cantidad ?? 1),
  );
  late String? _unidad = widget.inicial?.unidad;
  var _unidades = <Unidad>[];

  @override
  void initState() {
    super.initState();
    _cargarUnidades();
  }

  @override
  void dispose() {
    _cantidad.dispose();
    super.dispose();
  }

  Future<void> _cargarUnidades() async {
    try {
      final lista = await Api.get(
        'ingesta/alimentos/${Uri.encodeComponent(widget.alimento.codigo)}/unidades',
      ) as List;
      if (mounted)
        setState(
          () =>
              _unidades = [for (final u in lista) Unidad.desdeJson(u as Json)],
        );
    } on ApiError {
      // Sin el listado se puede agregar igual en porciones base.
    }
  }

  double? get _valor =>
      double.tryParse(_cantidad.text.trim().replaceAll(',', '.'));

  void _avisar() {
    setState(() {});
    final v = _valor;
    widget.onChanged(
      v == null || v <= 0 || v > 100000 ? null : (cantidad: v, unidad: _unidad),
    );
  }

  String _equivalencia() {
    final valor = _valor;
    final unidad = _unidades.where((u) => u.nombre == _unidad).firstOrNull;
    if (valor != null && unidad != null)
      return 'Equivale a ${fmtNum(valor * unidad.gramos, 1)} g';
    final a = widget.alimento;
    return valor == null || valor <= 0
        ? 'Ingresa una cantidad mayor a 0'
        : '${fmtNum(valor)} × porción ≈ ${(a.kcal * valor).round()} kcal';
  }

  @override
  Widget build(BuildContext context) {
    final unidad = _unidad;
    final aviso = widget.aviso;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: EqField(
                etiqueta: 'Cantidad',
                child: TextField(
                  controller: _cantidad,
                  enabled: widget.habilitado,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => _avisar(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: EqField(
                etiqueta: 'Unidad',
                child: CampoOpciones<String?>(
                  valor: unidad,
                  compacto: true,
                  titulo: 'Unidad',
                  opciones: [
                    const OpcionCampo<String?>(null, 'Porción'),
                    // La unidad ya elegida sigue en la lista mientras cargan
                    // las demás.
                    if (unidad != null &&
                        !_unidades.any((u) => u.nombre == unidad))
                      OpcionCampo<String?>(unidad, unidad),
                    for (final u in _unidades)
                      OpcionCampo<String?>(u.nombre, u.nombre),
                  ],
                  onChanged: widget.habilitado
                      ? (u) {
                          _unidad = u;
                          _avisar();
                        }
                      : null,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: EqSpace.sm),
        if (aviso != null)
          Text(aviso, style: EqText.bodySm.copyWith(color: EqColors.errorText))
        else
          Text(
            _equivalencia(),
            style: EqText.caption.copyWith(
              letterSpacing: 0,
              color: EqColors.textFaint,
            ),
          ),
      ],
    );
  }
}

/// Dónde quedó el alimento, para el aviso final.
typedef _Destino = ({String dieta, String comida});

/// Elige dieta y comida y agrega el alimento. Las comidas y el bloqueo se leen
/// de GET ingesta de la dieta elegida.
class _DialogoAgregar extends StatefulWidget {
  const _DialogoAgregar(this.alimento);

  final AlimentoBusqueda alimento;

  @override
  State<_DialogoAgregar> createState() => _DialogoAgregarState();
}

class _DialogoAgregarState extends State<_DialogoAgregar> {
  List<DietaGuardada>? _dietas;
  Ingesta? _ingesta;
  String? _fecha;
  String? _comida;
  Porcion? _porcion = porcionBase;
  var _cargando = true;
  var _agregando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  /// Arranca en la dieta abierta en "Mis dietas"; si no hay, en la más reciente.
  Future<void> _iniciar() async {
    try {
      var ingesta = Cambios.ingestaActual.value;
      if (ingesta == null || ingesta.vacia) {
        ingesta = Ingesta.desdeJson(await Api.get('ingesta') as Json);
        if (ingesta.vacia && ingesta.dietas.isNotEmpty) {
          ingesta = Ingesta.desdeJson(
            await Api.get('ingesta', {
              'fecha': fechaDietaMasReciente(ingesta.dietas),
            }) as Json,
          );
        }
      }
      if (!mounted) return;
      final actual = ingesta;
      setState(() {
        _dietas = actual.dietas;
        if (!actual.vacia) _usar(actual);
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detalle);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  void _usar(Ingesta ingesta) {
    _ingesta = ingesta;
    _fecha = ingesta.fecha;
    final comidas = ingesta.comidas.map((c) => c.nombre);
    if (!comidas.contains(_comida)) _comida = comidas.firstOrNull;
  }

  Future<void> _elegirDieta(String? fecha) async {
    if (fecha == null || fecha == _fecha) return;
    setState(() {
      _fecha = fecha;
      _cargando = true;
      _error = null;
    });
    try {
      final ingesta = Ingesta.desdeJson(
        await Api.get('ingesta', {'fecha': fecha}) as Json,
      );
      if (mounted && _fecha == fecha) setState(() => _usar(ingesta));
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detalle);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _agregar() async {
    final ingesta = _ingesta!;
    final comida = _comida!;
    final porcion = _porcion;
    if (porcion == null) {
      setState(() => _error = 'Ingrese una cantidad mayor a 0');
      return;
    }
    setState(() {
      _agregando = true;
      _error = null;
    });
    try {
      await agregarAlimento(
        widget.alimento,
        comida: comida,
        fecha: ingesta.fecha,
        porcion: porcion,
      );
      if (!mounted) return;
      Cambios.avisar(fechaIngesta: ingesta.fecha);
      final dieta = ingesta.nombre.isEmpty
          ? fechaVista(ingesta.fecha)
          : ingesta.nombre;
      Navigator.of(context).pop<_Destino>((dieta: dieta, comida: comida));
    } on AgregadoSinAjuste catch (e) {
      if (!mounted) return;
      // Ya quedó en la dieta: se avisa para no duplicarlo con otro intento.
      Cambios.avisar(fechaIngesta: ingesta.fecha);
      mostrarMensaje(context, e.detalle);
      Navigator.of(context).pop();
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detalle);
    } finally {
      if (mounted) setState(() => _agregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dietas = _dietas;
    final ingesta = _ingesta;
    final bloqueo = ingesta?.bloqueo;
    final listo =
        !_cargando &&
        !_agregando &&
        ingesta != null &&
        bloqueo == null &&
        _comida != null;
    return HojaInferior(
      titulo: 'Agregar a una dieta',
      subtitulo: widget.alimento.descripcion,
      pie: dietas == null || dietas.isEmpty
          ? null
          : PieFormulario(
              texto: _agregando ? 'Agregando…' : 'Agregar',
              onPressed: listo ? _agregar : null,
              error: _error,
            ),
      child: ListView(
        padding: const EdgeInsets.all(EqSpace.lg),
        children: [
          if (dietas == null)
            _error != null
                ? Text(_error!, style: EqText.bodySm)
                : const SizedBox(height: 96, child: Cargando())
          else if (dietas.isEmpty)
            Text(
              'Aún no tienes dietas. Crea una en "Mis dietas" para agregarle alimentos.',
              style: EqText.bodySm,
            )
          else ...[
            EqField(
              etiqueta: 'Dieta',
              child: CampoOpciones<String>(
                valor: _fecha,
                hint: 'Elija una dieta',
                titulo: 'Mis dietas',
                icono: Icons.restaurant_menu,
                opciones: [
                  for (final d in dietas)
                    OpcionCampo(
                      d.fecha,
                      d.titulo.trim().isEmpty
                          ? 'Dieta sin nombre'
                          : d.titulo.trim(),
                      detalle: fechaVista(d.fecha),
                    ),
                ],
                onChanged: _agregando ? null : _elegirDieta,
              ),
            ),
            const SizedBox(height: EqSpace.md),
            EqField(
              etiqueta: 'Comida',
              child: CampoOpciones<String>(
                valor: _comida,
                hint: 'Elija una comida',
                titulo: 'Comida',
                icono: Icons.schedule_outlined,
                opciones: [
                  for (final c in ingesta?.comidas ?? const <ComidaIngesta>[])
                    OpcionCampo(c.nombre, c.nombre),
                ],
                onChanged: _cargando || _agregando
                    ? null
                    : (c) => setState(() => _comida = c),
              ),
            ),
            const SizedBox(height: EqSpace.md),
            _CamposPorcion(
              alimento: widget.alimento,
              habilitado: !_agregando,
              aviso: bloqueo,
              onChanged: (p) => setState(() => _porcion = p),
            ),
          ],
        ],
      ),
    );
  }
}

class _Macro extends StatelessWidget {
  const _Macro({
    required this.icono,
    required this.nombre,
    required this.valor,
    required this.color,
  });

  final IconData icono;
  final String nombre;
  final String valor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return EqCard(
      sombra: false,
      color: color.withValues(alpha: 0.08),
      borde: color.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color),
          const SizedBox(height: EqSpace.sm),
          Text(
            nombre,
            style: EqText.bodySm,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(valor, style: EqText.h4.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
