import 'package:flutter/material.dart';

import '../theme/eq_tokens.dart';

/// Una opción de [CampoOpciones].
class OpcionCampo<T> {
  const OpcionCampo(this.valor, this.texto, {this.detalle});

  final T valor;
  final String texto;

  /// Segunda línea opcional (en el campo y en la tarjeta de la hoja).
  final String? detalle;
}

/// Reemplazo de los desplegables con el diseño del selector de dietas: un
/// campo con borde que, al tocarlo, abre una hoja inferior con tarjetas
/// seleccionables. Tocar una tarjeta la elige y cierra la hoja.
///
/// [compacto] es para columnas angostas (unidades): sin ícono ni detalle.
/// [onChanged] null deja el campo deshabilitado. Con [validator] se integra a
/// un `Form` como un campo más.
class CampoOpciones<T> extends StatelessWidget {
  const CampoOpciones({
    super.key,
    required this.valor,
    required this.opciones,
    required this.onChanged,
    this.hint = 'Seleccione una opción',
    this.titulo,
    this.icono,
    this.compacto = false,
    this.validator,
  });

  final T? valor;
  final List<OpcionCampo<T>> opciones;
  final ValueChanged<T>? onChanged;
  final String hint;

  /// Título de la hoja; por defecto, el [hint].
  final String? titulo;
  final IconData? icono;
  final bool compacto;
  final String? Function(T? valor)? validator;

  OpcionCampo<T>? get _elegida {
    for (final o in opciones) {
      if (o.valor == valor) return o;
    }
    return null;
  }

  Future<void> _abrir(BuildContext context) async {
    final elegida = await abrirHojaOpciones<T>(
      context,
      titulo: titulo ?? hint,
      opciones: opciones,
      valor: valor,
      icono: compacto ? null : icono,
    );
    if (elegida != null && elegida.valor != valor) onChanged?.call(elegida.valor);
  }

  @override
  Widget build(BuildContext context) {
    final o = _elegida;
    final activo = onChanged != null;
    Widget campo(String? error) => CampoSelector(
      icono: compacto ? null : icono,
      titulo: o?.texto ?? hint,
      detalle: compacto ? null : o?.detalle,
      apagado: o == null,
      compacto: compacto,
      error: error,
      semantica: o == null ? '$hint. Elegir' : '${o.texto}. Cambiar',
      onTap: activo ? () => _abrir(context) : null,
    );
    final validar = validator;
    if (validar == null) return campo(null);
    // El valor lo maneja el padre; el FormField solo aporta la validación.
    return FormField<T>(
      validator: (_) => validar(valor),
      builder: (estado) => campo(estado.errorText),
    );
  }
}

/// Hoja con las [opciones] en tarjetas; devuelve la elegida o null si se cerró.
/// Con más de 10 opciones muestra un buscador.
Future<OpcionCampo<T>?> abrirHojaOpciones<T>(
  BuildContext context, {
  required String titulo,
  required List<OpcionCampo<T>> opciones,
  required T? valor,
  IconData? icono,
}) {
  return showModalBottomSheet<OpcionCampo<T>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: _HojaOpciones<T>(
          titulo: titulo,
          opciones: opciones,
          valor: valor,
          icono: icono,
        ),
      ),
    ),
  );
}

class _HojaOpciones<T> extends StatefulWidget {
  const _HojaOpciones({
    required this.titulo,
    required this.opciones,
    required this.valor,
    required this.icono,
  });

  final String titulo;
  final List<OpcionCampo<T>> opciones;
  final T? valor;
  final IconData? icono;

  @override
  State<_HojaOpciones<T>> createState() => _HojaOpcionesState<T>();
}

class _HojaOpcionesState<T> extends State<_HojaOpciones<T>> {
  var _filtro = '';

  static String _normal(String t) => t
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u');

  @override
  Widget build(BuildContext context) {
    final todas = widget.opciones;
    final buscador = todas.length > 10;
    final f = _normal(_filtro.trim());
    final visibles = f.isEmpty
        ? todas
        : [
            for (final o in todas)
              if (_normal('${o.texto} ${o.detalle ?? ''}').contains(f)) o,
          ];
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: EqSpace.sm),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(EqSpace.md, 12, EqSpace.xs, 0),
            child: Row(
              children: [
                Expanded(child: Text(widget.titulo, style: EqText.h3)),
                IconButton(
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          if (buscador)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                EqSpace.md,
                EqSpace.xs,
                EqSpace.md,
                0,
              ),
              child: TextField(
                onChanged: (t) => setState(() => _filtro = t),
                decoration: const InputDecoration(
                  hintText: 'Buscar',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
          Flexible(
            child: visibles.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(EqSpace.lg),
                    child: Text(
                      'Sin resultados',
                      style: EqText.bodySm,
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(EqSpace.md),
                    itemCount: visibles.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: EqSpace.sm),
                    itemBuilder: (_, i) {
                      final o = visibles[i];
                      return TarjetaOpcion(
                        titulo: o.texto,
                        subtitulo: o.detalle,
                        icono: widget.icono,
                        elegida: o.valor == widget.valor,
                        onTap: () => Navigator.of(context).pop(o),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Campo de una línea con ícono, título, detalle y flechas; abre una hoja.
class CampoSelector extends StatelessWidget {
  const CampoSelector({
    super.key,
    required this.titulo,
    required this.semantica,
    required this.onTap,
    this.icono,
    this.detalle,
    this.apagado = false,
    this.compacto = false,
    this.error,
  });

  final IconData? icono;
  final String titulo;
  final String? detalle;
  final String semantica;

  /// null deja el campo deshabilitado.
  final VoidCallback? onTap;

  /// Sin valor elegido: el título va en gris.
  final bool apagado;

  /// Para columnas angostas: menos relleno y letra normal.
  final bool compacto;

  /// Mensaje de validación; pinta el borde en rojo.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final forma = BorderRadius.circular(EqRadius.md);
    final i = icono;
    final d = detalle;
    final e = error;
    final campo = Material(
      color: EqColors.surface,
      borderRadius: forma,
      child: InkWell(
        borderRadius: forma,
        onTap: onTap,
        child: Container(
          padding: compacto
              ? const EdgeInsets.fromLTRB(12, 12, 6, 12)
              : const EdgeInsets.fromLTRB(EqSpace.md, 10, 12, 10),
          decoration: BoxDecoration(
            borderRadius: forma,
            border: Border.all(
              color: e != null ? EqColors.error : EqColors.borderLight,
            ),
          ),
          child: Row(
            children: [
              if (i != null) ...[
                IconoOpcion(icono: i),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: compacto
                          ? EqText.body.copyWith(
                              color: apagado ? EqColors.textMuted : null,
                            )
                          : EqText.label.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: apagado ? EqColors.textMuted : null,
                            ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (d != null)
                      Text(
                        d,
                        style: EqText.bodySm.copyWith(fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Icon(
                Icons.unfold_more,
                size: compacto ? 20 : 24,
                color: EqColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semantica,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Opacity(opacity: onTap == null ? 0.5 : 1, child: campo),
          if (e != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 12),
              child: Text(
                e,
                style: EqText.caption.copyWith(
                  color: EqColors.error,
                  letterSpacing: 0,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Cuadro verde con ícono de los campos y tarjetas de selección.
class IconoOpcion extends StatelessWidget {
  const IconoOpcion({
    super.key,
    this.activo = false,
    this.icono = Icons.restaurant_menu,
  });

  final bool activo;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: activo
            ? EqColors.primary
            : EqColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(EqRadius.md),
      ),
      child: Icon(
        icono,
        size: 20,
        color: activo ? Colors.white : EqColors.primary,
      ),
    );
  }
}

/// Tarjeta seleccionable de las hojas: ícono opcional, título, marca de
/// elegida y, si la hay, una sección que se despliega al elegirla.
class TarjetaOpcion extends StatelessWidget {
  const TarjetaOpcion({
    super.key,
    required this.titulo,
    required this.elegida,
    required this.onTap,
    this.icono = Icons.restaurant_menu,
    this.subtitulo,
    this.chip,
    this.detalle,
  });

  final String titulo;
  final bool elegida;
  final VoidCallback onTap;
  final IconData? icono;
  final String? subtitulo;
  final String? chip;
  final Widget? detalle;

  @override
  Widget build(BuildContext context) {
    final forma = BorderRadius.circular(EqRadius.lg);
    final c = chip;
    final i = icono;
    final s = subtitulo;
    return Semantics(
      selected: elegida,
      button: true,
      child: Material(
        color: elegida
            ? EqColors.primary.withValues(alpha: 0.06)
            : EqColors.surface,
        borderRadius: forma,
        child: InkWell(
          borderRadius: forma,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: forma,
              border: Border.all(
                color: elegida ? EqColors.primary : EqColors.borderLight,
                width: elegida ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (i != null) ...[
                      IconoOpcion(activo: elegida, icono: i),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            style: EqText.label.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (s != null)
                            Text(
                              s,
                              style: EqText.bodySm.copyWith(fontSize: 13),
                            ),
                        ],
                      ),
                    ),
                    if (c != null) ...[
                      const SizedBox(width: EqSpace.sm),
                      ChipOpcion(c),
                    ],
                    SizedBox(
                      width: 40,
                      child: Icon(
                        elegida
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: elegida ? EqColors.primary : EqColors.textFaint,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: detalle ?? const SizedBox(width: double.infinity),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Etiqueta pequeña ("Abierta", "Actual") de las tarjetas.
class ChipOpcion extends StatelessWidget {
  const ChipOpcion(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: EqColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        texto,
        style: EqText.caption.copyWith(
          color: EqColors.primary,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
      ),
    );
  }
}
