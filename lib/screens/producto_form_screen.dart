import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/inventario_store.dart';
import '../data/proveedores_store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class ProductoFormScreen extends StatefulWidget {
  const ProductoFormScreen({super.key});

  /// Crea el estado del formulario de producto.
  @override
  State<ProductoFormScreen> createState() => _ProductoFormScreenState();
}

class _ProductoFormScreenState extends State<ProductoFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _stockMinimo = TextEditingController();
  final _stockMaximo = TextEditingController();
  final _cantidadInicial = TextEditingController(text: '0');
  // NUEVO: controlador para capturar el precio unitario del producto.
  final _precio = TextEditingController();
  final _descripcion = TextEditingController();
  TextEditingController? _marcaController;
  bool _guardando = false;

  // NUEVO: las cajas de texto usan letra negra en ambos temas.
  static const _inputTextStyle = TextStyle(color: Colors.black);

  /// Acceso rápido a la instancia compartida del inventario.
  InventarioStore get _store => InventarioStore.instance;

  /// Libera los controladores de texto del formulario.
  @override
  void dispose() {
    _nombre.dispose();
    _stockMinimo.dispose();
    _stockMaximo.dispose();
    _cantidadInicial.dispose();
    _precio.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  /// Valida el formulario y guarda el producto en la base de datos.
  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_guardando) return;

    setState(() => _guardando = true);
    final agregado = await _store.agregarProducto(
      nombre: _nombre.text,
      marca: _marcaController?.text ?? '',
      stockMinimo: int.parse(_stockMinimo.text.trim()),
      stockMaximo: int.parse(_stockMaximo.text.trim()),
      cantidadInicial: int.tryParse(_cantidadInicial.text.trim()) ?? 0,
      // NUEVO: se envía el precio capturado al inventario.
      precio: double.tryParse(_precio.text.trim().replaceAll(',', '.')) ?? 0,
      descripcion: _descripcion.text,
    );
    if (!mounted) return;
    setState(() => _guardando = false);

    if (!agregado) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _store.error ??
                'No se pudo agregar el producto. Verifica los datos.',
          ),
        ),
      );
      return;
    }

    Navigator.of(context).pop(true);
  }

  /// Construye el formulario para registrar un producto nuevo.
  @override
  Widget build(BuildContext context) {
    final baseTheme = Theme.of(context);
    final isDark = baseTheme.brightness == Brightness.dark;
    // NUEVO: en modo oscuro el formulario usa un fondo gris claro. Las
    // etiquetas y el texto de las cajas son negros en ambos temas para que
    // siempre sean legibles.
    final formTheme = baseTheme.copyWith(
      inputDecorationTheme: baseTheme.inputDecorationTheme.copyWith(
        fillColor: isDark ? const Color(0xFFE6E6E6) : null,
        labelStyle: const TextStyle(color: Colors.black),
        floatingLabelStyle: const TextStyle(color: Colors.black),
        hintStyle: const TextStyle(color: Colors.black54),
        prefixStyle: const TextStyle(color: Colors.black),
        suffixIconColor: Colors.black,
        errorStyle: const TextStyle(color: AppColors.error),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'NUEVO PRODUCTO'),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    Text(
                      'DATOS DEL PRODUCTO',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                        color: isDark ? AppColors.paleBlue : AppColors.navy,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Theme(
                      data: formTheme,
                      child: SectionCard(
                        color: isDark ? const Color(0xFFC9C9C9) : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextFormField(
                              controller: _nombre,
                              style: _inputTextStyle,
                              textCapitalization: TextCapitalization.characters,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Nombre del producto',
                                hintText: 'Ej. AGUA PURIFICADA 1L',
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Ingresa el nombre del producto.';
                                }
                                if (_store.existe(value)) {
                                  return 'Ya existe un producto con ese nombre.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            Autocomplete<String>(
                              optionsBuilder: (textEditingValue) {
                                final consulta = textEditingValue.text
                                    .trim()
                                    .toUpperCase();
                                // Los proveedores vienen de la base de datos.
                                final marcas =
                                    ProveedoresStore.instance.proveedores;
                                if (consulta.isEmpty) return marcas;
                                return marcas.where(
                                  (marca) => marca.contains(consulta),
                                );
                              },
                              onSelected: (_) {},
                              fieldViewBuilder:
                                  (
                                    context,
                                    controller,
                                    focusNode,
                                    onFieldSubmitted,
                                  ) {
                                    _marcaController = controller;
                                    return TextFormField(
                                      controller: controller,
                                      focusNode: focusNode,
                                      style: _inputTextStyle,
                                      textCapitalization:
                                          TextCapitalization.characters,
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                        labelText: 'Marca',
                                        hintText: 'Buscar marca...',
                                        suffixIcon: Icon(Icons.search),
                                      ),
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Ingresa o selecciona una marca.';
                                        }
                                        return null;
                                      },
                                    );
                                  },
                            ),
                            const SizedBox(height: 14),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _stockMinimo,
                                    style: _inputTextStyle,
                                    keyboardType: TextInputType.number,
                                    textInputAction: TextInputAction.next,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    decoration: const InputDecoration(
                                      labelText: 'Stock mínimo',
                                      hintText: '0',
                                    ),
                                    validator: (value) {
                                      final minimo = int.tryParse(
                                        value?.trim() ?? '',
                                      );
                                      if (minimo == null) {
                                        return 'Requerido';
                                      }
                                      if (minimo < 0) {
                                        return 'Mínimo inválido';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _stockMaximo,
                                    style: _inputTextStyle,
                                    keyboardType: TextInputType.number,
                                    textInputAction: TextInputAction.next,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    decoration: const InputDecoration(
                                      labelText: 'Stock máximo',
                                      hintText: '50',
                                    ),
                                    validator: (value) {
                                      final maximo = int.tryParse(
                                        value?.trim() ?? '',
                                      );
                                      if (maximo == null) {
                                        return 'Requerido';
                                      }
                                      if (maximo <= 0) {
                                        return 'Máximo inválido';
                                      }
                                      final minimo = int.tryParse(
                                        _stockMinimo.text.trim(),
                                      );
                                      if (minimo != null && maximo < minimo) {
                                        return 'Menor al mínimo';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            // NUEVO: campo para el precio unitario del producto.
                            TextFormField(
                              controller: _precio,
                              style: _inputTextStyle,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Precio unitario',
                                hintText: '0.00',
                                prefixText: '\$ ',
                              ),
                              validator: (value) {
                                final precio = double.tryParse(
                                  (value ?? '').trim().replaceAll(',', '.'),
                                );
                                if (precio == null) {
                                  return 'Ingresa un precio válido.';
                                }
                                if (precio < 0) {
                                  return 'El precio no puede ser negativo.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _cantidadInicial,
                              style: _inputTextStyle,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Cantidad inicial',
                                hintText: '0',
                              ),
                              validator: (value) {
                                if (value != null && value.trim().isNotEmpty) {
                                  final cantidad = int.tryParse(value.trim());
                                  if (cantidad == null || cantidad < 0) {
                                    return 'Cantidad inválida';
                                  }
                                  final maximo = int.tryParse(
                                    _stockMaximo.text.trim(),
                                  );
                                  if (maximo != null && cantidad > maximo) {
                                    return 'Supera el stock máximo';
                                  }
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _descripcion,
                              style: _inputTextStyle,
                              textCapitalization: TextCapitalization.sentences,
                              minLines: 2,
                              maxLines: 4,
                              decoration: const InputDecoration(
                                labelText: 'Descripción (opcional)',
                                hintText: 'Detalles del producto...',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _guardando ? null : _guardar,
                      child: _guardando
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : const Text('GUARDAR PRODUCTO'),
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
