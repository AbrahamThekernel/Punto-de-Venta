import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/data.dart';
import '../data/inventario_store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class ProductoFormScreen extends StatefulWidget {
  const ProductoFormScreen({super.key});

  @override
  State<ProductoFormScreen> createState() => _ProductoFormScreenState();
}

class _ProductoFormScreenState extends State<ProductoFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _stockMinimo = TextEditingController();
  final _stockMaximo = TextEditingController();
  final _cantidadInicial = TextEditingController(text: '0');
  final _descripcion = TextEditingController();
  TextEditingController? _marcaController;

  InventarioStore get _store => InventarioStore.instance;

  @override
  void dispose() {
    _nombre.dispose();
    _stockMinimo.dispose();
    _stockMaximo.dispose();
    _cantidadInicial.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  void _guardar() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final agregado = _store.agregarProducto(
      nombre: _nombre.text,
      marca: _marcaController?.text ?? '',
      stockMinimo: int.parse(_stockMinimo.text.trim()),
      stockMaximo: int.parse(_stockMaximo.text.trim()),
      cantidadInicial: int.tryParse(_cantidadInicial.text.trim()) ?? 0,
      descripcion: _descripcion.text,
    );

    if (!agregado) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo agregar el producto. Verifica los datos.'),
        ),
      );
      return;
    }

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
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
                    const Text(
                      'DATOS DEL PRODUCTO',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                        color: AppColors.navy,
                      ),
                    ),
                    const SizedBox(height: 18),
                    SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextFormField(
                            controller: _nombre,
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
                              if (consulta.isEmpty) return marcasDisponibles;
                              return marcasDisponibles.where(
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
                          TextFormField(
                            controller: _cantidadInicial,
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
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _guardar,
                      child: const Text('GUARDAR PRODUCTO'),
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
