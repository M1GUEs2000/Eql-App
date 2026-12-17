import 'campo_opciones.dart';
import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/models.dart';
import '../theme/eq_tokens.dart';
import 'alimento_tile.dart';
import 'eq_basicos.dart';
import 'popup_alimento.dart';

/// Filtros de GET ingesta/alimentos/buscar: tipo vacío, A o P, o soloDespensa.
enum _Pestana {
  todos('Platos y alimentos', ''),
  platos('Platos', 'P'),
  alimentos('Alimentos', 'A'),
  despensa('Mi despensa', '');

  const _Pestana(this.nombre, this.tipo);
  final String nombre;
  final String tipo;
}

typedef _Comparador = int Function(AlimentoBusqueda a, AlimentoBusqueda b);

_Comparador _mayorPrimero(double Function(AlimentoBusqueda) valor) =>
    (a, b) => valor(b).compareTo(valor(a));

final _ordenes = <String, _Comparador>{
  'A-Z': (a, b) => a.descripcion.compareTo(b.descripcion),
  'Z-A': (a, b) => b.descripcion.compareTo(a.descripcion),
  'Calorías': _mayorPrimero((a) => a.kcal),
  'Proteínas': _mayorPrimero((a) => a.proteinas),
  'Carbohidratos': _mayorPrimero((a) => a.carbohidratos),
  'Grasas': _mayorPrimero((a) => a.grasa),
};

/// Buscador, pestañas, orden y resultados. Lo usan la pantalla Buscar alimentos
/// y la hoja "Agregar" de la dieta; esta última pasa [seleccionados] para marcar.
class BuscadorAlimentos extends StatefulWidget {
  const BuscadorAlimentos({
    super.key,
    this.seleccionados,
    this.onToggle,
    this.onInfo,
    this.nota,
  });

  final Set<AlimentoBusqueda>? seleccionados;
  final ValueChanged<AlimentoBusqueda>? onToggle;

  /// Botón de información al seleccionar; sin él abre la ficha sin "Agregar".
  final ValueChanged<AlimentoBusqueda>? onInfo;

  /// Texto extra de cada resultado, p. ej. la cantidad elegida.
  final String? Function(AlimentoBusqueda)? nota;

  @override
  State<BuscadorAlimentos> createState() => _BuscadorAlimentosState();
}

class _BuscadorAlimentosState extends State<BuscadorAlimentos> {
  final _busqueda = TextEditingController();
  var _pestana = _Pestana.todos;
  var _orden = _ordenes.keys.first;
  List<AlimentoBusqueda>? _resultados;
  var _cargando = false;
  String? _error;

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    final escrito = _busqueda.text.trim();
    FocusScope.of(context).unfocus();
    final despensa = _pestana == _Pestana.despensa;
    if (escrito.isEmpty && !despensa) return;
    // La API exige término; en Mi despensa sin texto se manda "%", que el LIKE
    // del servidor toma como comodín y devuelve toda la despensa (máximo 50).
    final termino = escrito.isEmpty ? '%' : escrito;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final lista = await Api.get('ingesta/alimentos/buscar', {
        'termino': termino,
        'tipo': _pestana.tipo,
        if (despensa) 'soloDespensa': true,
      }) as List;
      if (!mounted) return;
      setState(
        () => _resultados = [
          for (final a in lista) AlimentoBusqueda.desdeJson(a as Json),
        ],
      );
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detalle);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  void _cambiarPestana(_Pestana p) {
    setState(() => _pestana = p);
    if (p == _Pestana.despensa || _busqueda.text.trim().isNotEmpty) _buscar();
  }

  @override
  Widget build(BuildContext context) {
    final seleccionados = widget.seleccionados;
    final resultados = [...?_resultados]..sort(_ordenes[_orden]);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            EqSpace.md,
            EqSpace.md,
            EqSpace.md,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _busqueda,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _buscar(),
                  decoration: const InputDecoration(
                    hintText: 'Buscar alimentos...',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              const SizedBox(width: EqSpace.sm),
              FilledButton(
                onPressed: _cargando ? null : _buscar,
                child: const Text('Buscar'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 32,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: EqSpace.md),
            itemCount: _Pestana.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: EqSpace.sm),
            itemBuilder: (_, i) {
              final p = _Pestana.values[i];
              return EqChip(
                texto: p.nombre,
                activo: p == _pestana,
                onTap: () => _cambiarPestana(p),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            EqSpace.md,
            EqSpace.xs,
            EqSpace.md,
            0,
          ),
          child: Row(
            children: [
              Text('Ordenar por:', style: EqText.bodySm),
              const SizedBox(width: EqSpace.sm),
              SizedBox(
                width: 150,
                child: CampoOpciones<String>(
                  valor: _orden,
                  compacto: true,
                  titulo: 'Ordenar por',
                  opciones: [for (final o in _ordenes.keys) OpcionCampo(o, o)],
                  onChanged: (o) => setState(() => _orden = o),
                ),
              ),
              const SizedBox(width: EqSpace.sm),
              // Con letra grande se recorta en vez de desbordar.
              Expanded(
                child: _resultados == null
                    ? const SizedBox.shrink()
                    : Text(
                        '${resultados.length} resultados',
                        style: EqText.caption.copyWith(letterSpacing: 0),
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _cargando
              ? const Cargando()
              : _error != null
              ? ErrorCarga(_error!, onReintentar: _buscar)
              : _resultados == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: EqSpace.lg),
                    child: Text(
                      'Escribe un alimento o plato y toca Buscar',
                      style: EqText.bodySm,
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : resultados.isEmpty
              ? Center(
                  child: Text(
                    'No se encontraron alimentos',
                    style: EqText.bodySm,
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    EqSpace.md,
                    EqSpace.sm,
                    EqSpace.md,
                    EqSpace.lg,
                  ),
                  itemCount: resultados.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: EqSpace.sm),
                  itemBuilder: (context, i) {
                    final a = resultados[i];
                    if (seleccionados == null) {
                      return AlimentoTile(
                        alimento: a,
                        onTap: () => mostrarDetalleAlimento(context, a),
                      );
                    }
                    return AlimentoTile(
                      alimento: a,
                      seleccionado: seleccionados.contains(a),
                      nota: widget.nota?.call(a),
                      infoEdita: widget.onInfo != null,
                      onTap: () => widget.onToggle?.call(a),
                      onInfo: widget.onInfo != null
                          ? () => widget.onInfo!(a)
                          : () => mostrarDetalleAlimento(
                              context,
                              a,
                              conAgregar: false,
                            ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
