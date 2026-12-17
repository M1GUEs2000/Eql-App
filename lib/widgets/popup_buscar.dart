import 'package:flutter/material.dart';

import '../data/models.dart';
import 'buscador_alimentos.dart';
import 'hoja_inferior.dart';
import 'popup_alimento.dart';

/// Alimento elegido para agregar y cuánto.
typedef AlimentoElegido = ({AlimentoBusqueda alimento, Porcion porcion});

/// Hoja para elegir varios alimentos y sumarlos a un tiempo de comida. Tocar
/// un alimento lo marca con 1 porción; su ficha permite elegir cantidad y unidad.
Future<List<AlimentoElegido>?> mostrarBuscadorParaAgregar(
  BuildContext context,
  String bloque,
) => abrirHoja<List<AlimentoElegido>>(context, _BuscadorParaAgregar(bloque));

class _BuscadorParaAgregar extends StatefulWidget {
  const _BuscadorParaAgregar(this.bloque);

  final String bloque;

  @override
  State<_BuscadorParaAgregar> createState() => _BuscadorParaAgregarState();
}

class _BuscadorParaAgregarState extends State<_BuscadorParaAgregar> {
  final _seleccionados = <AlimentoBusqueda, Porcion>{};

  void _toggle(AlimentoBusqueda a) {
    setState(() {
      if (_seleccionados.remove(a) == null) _seleccionados[a] = porcionBase;
    });
  }

  Future<void> _elegir(AlimentoBusqueda a) async {
    final porcion = await elegirPorcion(
      context,
      a,
      inicial: _seleccionados[a],
    );
    if (porcion != null && mounted) {
      setState(() => _seleccionados[a] = porcion);
    }
  }

  @override
  Widget build(BuildContext context) {
    return HojaInferior(
      titulo: 'Agregar alimentos',
      subtitulo: 'Se agregarán a ${widget.bloque}',
      pie: SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _seleccionados.isEmpty
              ? null
              : () => Navigator.of(context).pop([
                  for (final e in _seleccionados.entries)
                    (alimento: e.key, porcion: e.value),
                ]),
          child: Text('Agregar (${_seleccionados.length})'),
        ),
      ),
      child: BuscadorAlimentos(
        seleccionados: _seleccionados.keys.toSet(),
        onToggle: _toggle,
        onInfo: _elegir,
        nota: (a) {
          final p = _seleccionados[a];
          return p == null ? null : textoPorcion(p);
        },
      ),
    );
  }
}
