import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/models.dart';
import '../theme/eq_tokens.dart';
import 'campo_opciones.dart';
import 'hoja_inferior.dart';

/// Campo que muestra la dieta abierta; al tocarlo abre la hoja para elegir otra.
/// Devuelve por [onElegir] la fecha de la dieta elegida.
class CampoDieta extends StatelessWidget {
  const CampoDieta({super.key, required this.ingesta, required this.onElegir});

  final Ingesta ingesta;
  final ValueChanged<String> onElegir;

  Future<void> _abrir(BuildContext context) async {
    final fecha = await abrirHoja<String>(
      context,
      _HojaDietas(
        dietas: ingesta.dietas,
        actual: ingesta.fecha,
        abierta: ingesta.vacia ? null : ingesta,
      ),
    );
    if (fecha != null && fecha != ingesta.fecha) onElegir(fecha);
  }

  @override
  Widget build(BuildContext context) {
    final nombre = ingesta.vacia ? 'Sin dieta' : _nombre(ingesta.nombre);
    return CampoSelector(
      icono: Icons.restaurant_menu,
      titulo: nombre,
      detalle: fechaVista(ingesta.fecha),
      semantica: 'Dieta: $nombre, ${fechaVista(ingesta.fecha)}. Cambiar dieta',
      onTap: () => _abrir(context),
    );
  }
}

/// Campo del plan nutricional con el mismo diseño que [CampoDieta]: al tocarlo
/// abre la hoja para elegir un plan. Devuelve por [onElegir] el plan elegido.
class CampoPlan extends StatelessWidget {
  const CampoPlan({
    super.key,
    required this.plan,
    required this.planes,
    required this.onElegir,
  });

  final String? plan;
  final List<String> planes;
  final ValueChanged<String> onElegir;

  @override
  Widget build(BuildContext context) => CampoOpciones<String>(
    valor: plan,
    hint: 'Elige un plan nutricional',
    titulo: 'Planes nutricionales',
    icono: Icons.menu_book_outlined,
    opciones: [for (final p in planes) OpcionCampo(p, p)],
    onChanged: onElegir,
  );
}

/// Campo de la dieta de partida ("Desde otra dieta") con el mismo diseño que
/// [CampoDieta]: abre la hoja de dietas guardadas con su detalle.
class CampoDietaPartida extends StatelessWidget {
  const CampoDietaPartida({
    super.key,
    required this.dietas,
    required this.fecha,
    required this.onElegir,
  });

  final List<DietaGuardada> dietas;

  /// Fecha de la dieta elegida; null si todavía no hay.
  final String? fecha;
  final ValueChanged<String> onElegir;

  Future<void> _abrir(BuildContext context) async {
    final elegida = await abrirHoja<String>(
      context,
      _HojaDietas(
        dietas: dietas,
        actual: fecha,
        titulo: 'Dieta de partida',
        boton: 'Partir de esta dieta',
      ),
    );
    if (elegida != null && elegida != fecha) onElegir(elegida);
  }

  @override
  Widget build(BuildContext context) {
    final f = fecha;
    final dieta = f == null
        ? null
        : dietas.where((d) => d.fecha == f).firstOrNull;
    final guardadas = dietas.length == 1
        ? '1 dieta guardada'
        : '${dietas.length} dietas guardadas';
    return CampoSelector(
      icono: Icons.restaurant_menu,
      titulo: dieta == null ? 'Elige una dieta guardada' : _nombre(dieta.titulo),
      apagado: dieta == null,
      detalle: dieta == null ? guardadas : fechaVista(dieta.fecha),
      semantica: dieta == null
          ? 'Dieta de partida: ninguna. Elegir dieta'
          : 'Dieta de partida: ${_nombre(dieta.titulo)}, ${fechaVista(dieta.fecha)}. Cambiar dieta',
      onTap: () => _abrir(context),
    );
  }
}

String _nombre(String titulo) =>
    titulo.trim().isEmpty ? 'Dieta sin nombre' : titulo.trim();

/// Hoja con todas las dietas guardadas. Tocar una la despliega con sus datos
/// (fecha, alimentos, kcal); el botón del pie la confirma. Sirve para cambiar
/// la dieta abierta ([abierta]) y para elegir la dieta de partida.
class _HojaDietas extends StatefulWidget {
  const _HojaDietas({
    required this.dietas,
    required this.actual,
    this.abierta,
    this.titulo = 'Mis dietas',
    this.boton,
  });

  final List<DietaGuardada> dietas;

  /// Fecha ya elegida (la abierta, o la dieta de partida); null si ninguna.
  final String? actual;

  /// La ingesta abierta en pantalla: su detalle no se vuelve a pedir y lleva
  /// la etiqueta "Abierta".
  final Ingesta? abierta;
  final String titulo;

  /// Texto del botón; null usa el de "Mis dietas".
  final String? boton;

  @override
  State<_HojaDietas> createState() => _HojaDietasState();
}

class _HojaDietasState extends State<_HojaDietas> {
  late final List<DietaGuardada> _dietas = [...widget.dietas]
    ..sort((a, b) => b.fecha.compareTo(a.fecha));
  late String? _elegida = widget.actual;

  /// Detalle ya pedido por fecha; el de la abierta viene de la pantalla.
  late final Map<String, Future<Ingesta>> _detalles = {
    if (widget.abierta case final a?) a.fecha: Future.value(a),
  };

  Future<Ingesta> _detalle(String fecha) => _detalles.putIfAbsent(
    fecha,
    () async =>
        Ingesta.desdeJson(await Api.get('ingesta', {'fecha': fecha}) as Json),
  );

  @override
  Widget build(BuildContext context) {
    final elegida = _elegida;
    final cambia = elegida != null && elegida != widget.actual;
    final boton = widget.boton;
    return HojaInferior(
      titulo: widget.titulo,
      subtitulo: _dietas.length == 1
          ? '1 dieta guardada'
          : '${_dietas.length} dietas guardadas',
      pie: FilledButton.icon(
        onPressed: cambia ? () => Navigator.of(context).pop(elegida) : null,
        icon: const Icon(Icons.check),
        label: Text(
          boton != null
              ? (elegida == null ? 'Elige una dieta' : boton)
              : (cambia ? 'Ver esta dieta' : 'Ya estás viendo esta dieta'),
        ),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.all(EqSpace.md),
        itemCount: _dietas.length,
        separatorBuilder: (_, _) => const SizedBox(height: EqSpace.sm),
        itemBuilder: (_, i) {
          final d = _dietas[i];
          final esElegida = d.fecha == elegida;
          return _TarjetaDieta(
            dieta: d,
            elegida: esElegida,
            chip: d.fecha != widget.actual
                ? null
                : (widget.abierta != null ? 'Abierta' : 'Actual'),
            detalle: esElegida ? _detalle(d.fecha) : null,
            onTap: () => setState(() => _elegida = d.fecha),
          );
        },
      ),
    );
  }
}

class _TarjetaDieta extends StatelessWidget {
  const _TarjetaDieta({
    required this.dieta,
    required this.elegida,
    required this.chip,
    required this.detalle,
    required this.onTap,
  });

  final DietaGuardada dieta;
  final bool elegida;
  final String? chip;
  final Future<Ingesta>? detalle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TarjetaOpcion(
    titulo: _nombre(dieta.titulo),
    elegida: elegida,
    chip: chip,
    onTap: onTap,
    detalle: detalle == null ? null : _Detalle(dieta.fecha, detalle!),
  );
}

/// Datos de la dieta desplegada: fecha, alimentos, comidas con alimentos y kcal.
class _Detalle extends StatelessWidget {
  const _Detalle(this.fecha, this.futuro);

  final String fecha;
  final Future<Ingesta> futuro;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: FutureBuilder<Ingesta>(
        future: futuro,
        builder: (context, snap) {
          final ing = snap.data;
          final cargando = snap.connectionState != ConnectionState.done;
          String valor(String Function(Ingesta) f) =>
              ing == null ? (cargando ? '…' : '—') : f(ing);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Divider(height: 1, color: EqColors.borderFaint),
              const SizedBox(height: 12),
              _Dato(Icons.event_outlined, 'Fecha', fechaVista(fecha)),
              _Dato(
                Icons.restaurant_outlined,
                'Alimentos',
                valor(
                  (i) => i.totalItems == 1
                      ? '1 alimento'
                      : '${i.totalItems} alimentos',
                ),
              ),
              _Dato(
                Icons.schedule_outlined,
                'Comidas',
                valor((i) {
                  final n = i.comidas.where((c) => c.items.isNotEmpty).length;
                  return n == 1 ? '1 con alimentos' : '$n con alimentos';
                }),
              ),
              _Dato(
                Icons.local_fire_department_outlined,
                'Energía',
                valor((i) {
                  final o = i.objetivos;
                  return o.objKcal > 0
                      ? '${o.kcal.round()} de ${o.objKcal.round()} kcal'
                      : '${o.kcal.round()} kcal';
                }),
              ),
              if (snap.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'No se pudo cargar el detalle',
                    style: EqText.bodySm.copyWith(color: EqColors.error),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.icono, this.etiqueta, this.valor);

  final IconData icono;
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icono, size: 18, color: EqColors.textMuted),
          const SizedBox(width: EqSpace.sm),
          Text(etiqueta, style: EqText.bodySm),
          const Spacer(),
          Text(
            valor,
            style: EqText.label.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
