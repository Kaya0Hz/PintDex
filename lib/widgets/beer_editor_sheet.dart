import 'dart:io';

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/widgets/beer_bottle_rating.dart';
import 'package:beer_tracker/widgets/image_preview_dialog.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class BeerEditorSheet extends StatefulWidget {
  const BeerEditorSheet({super.key, required this.repository, required this.settings, this.initial});

  final BeerRepository repository;
  final AppSettings settings;
  final BeerEntry? initial;

  @override
  State<BeerEditorSheet> createState() => _BeerEditorSheetState();
}

class _BeerEditorSheetState extends State<BeerEditorSheet> {
  static const _customPurchaseSelection = '__custom__';

  late final TextEditingController _titleController;
  late final TextEditingController _breweryController;
  late final TextEditingController _styleController;
  late final TextEditingController _abvController;
  late final TextEditingController _ibuController;
  late final TextEditingController _notesController;
  late final TextEditingController _purchaseLocationController;
  late final TextEditingController _pricePerUnitController;
  late final TextEditingController _totalCostController;
  late BeerType _type;
  late PurchaseLocationType _purchaseLocationType;
  late String _purchaseSelection;
  late ProductFormat _productFormat;
  late final List<String> _selectedFlavorProfiles;
  DateTime? _purchaseDate;
  XFile? _image;
  late double _imageScale;
  late double _imageOffsetX;
  late double _imageOffsetY;
  int _sweetnessRating = 5;
  int _bitternessRating = 6;
  int _bodyRating = 6;
  int _acidityRating = 3;
  int _overallRating = 7;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initial?.title ?? '');
    _breweryController = TextEditingController(text: widget.initial?.brewery ?? '');
    _styleController = TextEditingController(text: widget.initial?.style ?? '');
    _abvController = TextEditingController(text: widget.initial?.abv?.toString() ?? '');
    _ibuController = TextEditingController(text: widget.initial?.ibu?.toString() ?? '');
    _notesController = TextEditingController(text: widget.initial?.notes ?? '');
    _purchaseLocationController = TextEditingController(text: widget.initial?.purchaseLocation ?? '');
    _pricePerUnitController = TextEditingController(text: widget.initial?.pricePerUnit?.toString() ?? '');
    _totalCostController = TextEditingController(text: widget.initial?.totalCost?.toString() ?? '');
    _type = widget.initial?.type ?? BeerType.ale;
    _purchaseLocationType = widget.initial?.purchaseLocationType ?? PurchaseLocationType.other;
    _productFormat = widget.initial?.productFormat ?? ProductFormat.other;
    _selectedFlavorProfiles = [...widget.initial?.flavorProfiles ?? const <String>[]];
    _sweetnessRating = widget.initial?.sweetnessRating ?? 5;
    _bitternessRating = widget.initial?.bitternessRating ?? 6;
    _bodyRating = widget.initial?.bodyRating ?? 6;
    _acidityRating = widget.initial?.acidityRating ?? 3;
    _overallRating = widget.initial?.overallRating ?? 7;
    _purchaseDate = widget.initial?.purchaseDate;
    _imageScale = widget.initial?.imageScale ?? 1.0;
    _imageOffsetX = widget.initial?.imageOffsetX ?? 0.0;
    _imageOffsetY = widget.initial?.imageOffsetY ?? 0.0;
    _purchaseSelection = _resolveInitialPurchaseSelection();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _breweryController.dispose();
    _styleController.dispose();
    _abvController.dispose();
    _ibuController.dispose();
    _notesController.dispose();
    _purchaseLocationController.dispose();
    _pricePerUnitController.dispose();
    _totalCostController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (kIsWeb) return;

    if (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS) {
      await _showImageSourceSheet();
      return;
    }

    await _pickImageFromFile();
  }

  Future<void> _showImageSourceSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Take photo'),
              onTap: () async {
                Navigator.of(context).pop();
                await _pickImageFromSource(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Choose photo'),
              onTap: () async {
                Navigator.of(context).pop();
                await _pickImageFromSource(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.close_rounded),
              title: const Text('Cancel'),
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImageFromFile() async {
    final picked = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: 'Images',
          extensions: ['jpg', 'jpeg', 'png', 'webp', 'heic'],
        ),
      ],
    );
    if (picked != null) {
      setState(() {
        _image = picked;
        _resetImageTransform();
      });
    }
  }

  Future<void> _pickImageFromSource(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 85, maxWidth: 1600);
      if (picked != null) {
        setState(() {
          _image = picked;
          _resetImageTransform();
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open ${source == ImageSource.camera ? 'camera' : 'photo library'}: $e')),
      );
    }
  }

  void _resetImageTransform() {
    _imageScale = 1.0;
    _imageOffsetX = 0.0;
    _imageOffsetY = 0.0;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final purchaseLocation = _usesCustomPurchaseLocation ? _purchaseLocationController.text : '';
    await widget.repository.upsertBeer(
      existing: widget.initial,
      draft: BeerDraft(
        title: _titleController.text,
        type: _type,
        sweetnessRating: _sweetnessRating,
        bitternessRating: _bitternessRating,
        bodyRating: _bodyRating,
        acidityRating: _acidityRating,
        overallRating: _overallRating,
        imageScale: _imageScale,
        imageOffsetX: _imageOffsetX,
        imageOffsetY: _imageOffsetY,
        brewery: _breweryController.text,
        style: _styleController.text,
        abv: _parseDouble(_abvController.text),
        ibu: _parseDouble(_ibuController.text),
        notes: _notesController.text,
        flavorProfiles: _selectedFlavorProfiles,
        purchaseLocationType: _purchaseLocationType,
        purchaseLocation: purchaseLocation,
        purchaseDate: _purchaseDate,
        productFormat: _productFormat,
        pricePerUnit: _parseDouble(_pricePerUnitController.text),
        totalCost: _parseDouble(_totalCostController.text),
        image: _image,
      ),
    );
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  String get _savedPurchaseSelectionPrefix => 'saved:';

  bool get _usesCustomPurchaseLocation =>
      _purchaseSelection == _customPurchaseSelection || _purchaseSelection.startsWith(_savedPurchaseSelectionPrefix);

  bool get _canSaveCustomPurchaseLocation {
    if (_purchaseSelection != _customPurchaseSelection) return false;
    final trimmed = _purchaseLocationController.text.trim();
    if (trimmed.isEmpty) return false;
    return !widget.settings.customPurchaseLocations.any((item) => item.toLowerCase() == trimmed.toLowerCase());
  }

  String _purchaseSelectionForType(PurchaseLocationType type) => 'type:${type.name}';

  String _purchaseSelectionForSaved(String value) => 'saved:$value';

  String _resolveInitialPurchaseSelection() {
    final existingLocation = _purchaseLocationController.text.trim();
    if (existingLocation.isNotEmpty) {
      for (final saved in widget.settings.customPurchaseLocations) {
        if (saved.toLowerCase() == existingLocation.toLowerCase()) {
          _purchaseLocationController.text = saved;
          return _purchaseSelectionForSaved(saved);
        }
      }
      return _customPurchaseSelection;
    }
    return switch (_purchaseLocationType) {
      PurchaseLocationType.bottleShop || PurchaseLocationType.pub || PurchaseLocationType.brewery =>
        _purchaseSelectionForType(_purchaseLocationType),
      PurchaseLocationType.bar => () {
          _purchaseLocationController.text = PurchaseLocationType.bar.label;
          return _customPurchaseSelection;
        }(),
      _ => _customPurchaseSelection,
    };
  }

  List<DropdownMenuItem<String>> _purchaseSelectionItems() {
    return [
      DropdownMenuItem(value: _purchaseSelectionForType(PurchaseLocationType.bottleShop), child: const Text('Bottle shop')),
      DropdownMenuItem(value: _purchaseSelectionForType(PurchaseLocationType.pub), child: const Text('Pub')),
      DropdownMenuItem(value: _purchaseSelectionForType(PurchaseLocationType.brewery), child: const Text('Brewery')),
      const DropdownMenuItem(value: _customPurchaseSelection, child: Text('Custom')),
      ...widget.settings.customPurchaseLocations
          .map((item) => DropdownMenuItem(value: _purchaseSelectionForSaved(item), child: Text(item))),
    ];
  }

  void _onPurchaseSelectionChanged(String? value) {
    if (value == null) return;
    setState(() {
      _purchaseSelection = value;
      if (value == _customPurchaseSelection) {
        _purchaseLocationType = PurchaseLocationType.other;
        return;
      }
      if (value.startsWith(_savedPurchaseSelectionPrefix)) {
        _purchaseLocationType = PurchaseLocationType.other;
        _purchaseLocationController.text = value.substring(_savedPurchaseSelectionPrefix.length);
        return;
      }
      _purchaseLocationType = PurchaseLocationTypeLabel.fromJsonValue(value.substring(5));
    });
  }

  Future<void> _saveCustomPurchaseLocation() async {
    final trimmed = _purchaseLocationController.text.trim();
    if (trimmed.isEmpty) return;
    await widget.settings.addCustomPurchaseLocation(trimmed);
    if (!mounted) return;
    var savedValue = trimmed;
    for (final item in widget.settings.customPurchaseLocations) {
      if (item.toLowerCase() == trimmed.toLowerCase()) {
        savedValue = item;
        break;
      }
    }
    setState(() {
      _purchaseLocationType = PurchaseLocationType.other;
      _purchaseLocationController.text = savedValue;
      _purchaseSelection = _purchaseSelectionForSaved(savedValue);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final image = _image ?? (widget.initial?.imagePath.isNotEmpty == true ? XFile(widget.initial!.imagePath) : null);

    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF140D09),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 56,
                    height: 5,
                    decoration: BoxDecoration(
                      color: scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  widget.initial == null ? 'Add beer' : 'Edit beer',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: const Color(0xFFF3E2BF)),
                ),
                const SizedBox(height: 6),
                Text(
                  'Mount the label, jot the notes, and score the pour.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFFE0C89C)),
                ),
                _SectionCard(
                  title: 'Beer',
                  children: [
                    TextField(
                      controller: _titleController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Beer title',
                        hintText: 'Optional manual name',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final type in BeerType.values.where((entry) => entry != BeerType.all))
                          ChoiceChip(
                            label: Text(type.label),
                            selected: _type == type,
                            onSelected: (_) => setState(() => _type = type),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 150,
                      child: AspectRatio(
                        aspectRatio: 180 / 304,
                        child: _ImagePickerTile(
                          image: image,
                          onTap: _pickImage,
                          imageScale: _imageScale,
                          imageOffsetX: _imageOffsetX,
                          imageOffsetY: _imageOffsetY,
                          onImageTransformChanged: (scale, offsetX, offsetY) {
                            setState(() {
                              _imageScale = scale;
                              _imageOffsetX = offsetX;
                              _imageOffsetY = offsetY;
                            });
                          },
                          onResetImageTransform: image == null
                              ? null
                              : () => setState(() {
                                  _resetImageTransform();
                                }),
                          onPreview: image == null ? null : () => showImagePreview(context, image.path, title: _titleController.text.isEmpty ? 'Beer photo' : _titleController.text),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        children: [
                          TextField(
                            controller: _breweryController,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(labelText: 'Brewery'),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _styleController,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(labelText: 'Style'),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _abvController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(labelText: 'ABV', hintText: 'e.g. 6.5'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _ibuController,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(labelText: 'IBU', hintText: 'e.g. 45'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _notesController,
                            maxLength: 60,
                            maxLines: 1,
                            decoration: const InputDecoration(
                              labelText: 'Notes',
                              hintText: 'Up to 60 characters for the card.',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _SectionCard(
                        title: 'Ratings',
                        children: [
                          _RatingEditor(label: 'Sweetness', value: _sweetnessRating, onChanged: (value) => setState(() => _sweetnessRating = value), compact: true),
                          const SizedBox(height: 8),
                          _RatingEditor(label: 'Bitterness', value: _bitternessRating, onChanged: (value) => setState(() => _bitternessRating = value), compact: true),
                          const SizedBox(height: 8),
                          _RatingEditor(label: 'Body', value: _bodyRating, onChanged: (value) => setState(() => _bodyRating = value), compact: true),
                          const SizedBox(height: 8),
                          _RatingEditor(label: 'Acidity', value: _acidityRating, onChanged: (value) => setState(() => _acidityRating = value), compact: true),
                          const SizedBox(height: 8),
                          _RatingEditor(label: 'Overall', value: _overallRating, onChanged: (value) => setState(() => _overallRating = value), compact: true),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 168,
                      child: _SectionCard(
                        title: 'Flavors',
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < 3; i++)
                                Padding(
                                  padding: EdgeInsets.only(right: i == 2 ? 0 : 6),
                                  child: _FlavorSlotTile(
                                    flavorKey: i < _selectedFlavorProfiles.length ? _selectedFlavorProfiles[i] : null,
                                    onTap: i < _selectedFlavorProfiles.length
                                        ? () => setState(() => _selectedFlavorProfiles.removeAt(i))
                                        : null,
                                    width: 40,
                                    height: 50,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: OutlinedButton.icon(
                              onPressed: _openFlavorPicker,
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Choose'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _GuideTile(
                  title: 'Quick guide',
                  items: const [
                    'Sweetness: how sweet or caramel-like it tastes.',
                    'Bitterness: hop bite and dry finish.',
                    'Body: how thick, heavy, or full it feels.',
                    'Acidity: tart, bright, or tangy edge.',
                  ],
                ),
                const SizedBox(height: 18),
                _SectionCard(
                  title: 'Purchase details',
                  children: [
                    DropdownButtonFormField<String>(
                      key: ValueKey(_purchaseSelection),
                      // ignore: deprecated_member_use
                      value: _purchaseSelection,
                      decoration: const InputDecoration(labelText: 'Bought at'),
                      items: _purchaseSelectionItems(),
                      onChanged: _onPurchaseSelectionChanged,
                    ),
                    if (_purchaseSelection == _customPurchaseSelection) ...[
                      const SizedBox(height: 14),
                      TextField(
                        controller: _purchaseLocationController,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: 'Custom bought at', hintText: 'Store, pub, taproom, or venue name'),
                      ),
                      if (_canSaveCustomPurchaseLocation) ...[
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: _saveCustomPurchaseLocation,
                            icon: const Icon(Icons.playlist_add_rounded),
                            label: const Text('Save to list'),
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 14),
                    DropdownButtonFormField<ProductFormat>(
                      // ignore: deprecated_member_use
                      value: _productFormat,
                      decoration: const InputDecoration(labelText: 'Serving size'),
                      items: ProductFormat.values
                          .map((format) => DropdownMenuItem(value: format, child: Text(format.label)))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _productFormat = value);
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _pricePerUnitController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Price per unit', hintText: 'e.g. 2.50'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _totalCostController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Total cost', hintText: 'e.g. 12.99'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _pickPurchaseDate,
                      icon: const Icon(Icons.event_rounded),
                      label: Text(_purchaseDate == null ? 'Set purchase date' : 'Purchase date: ${MaterialLocalizations.of(context).formatMediumDate(_purchaseDate!)}'),
                    ),
                    if (_purchaseDate != null) ...[
                      const SizedBox(height: 8),
                      TextButton(onPressed: () => setState(() => _purchaseDate = null), child: const Text('Clear date')),
                    ],
                  ],
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF5B4720),
                    foregroundColor: const Color(0xFFF7E6C2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: Color(0xFFD1A14A)),
                    ),
                  ),
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_rounded),
                  label: Text(_saving ? 'Saving...' : 'Save beer'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openFlavorPicker() async {
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _FlavorPickerSheet(initial: _selectedFlavorProfiles),
    );
    if (result != null && mounted) {
      setState(() {
        _selectedFlavorProfiles
          ..clear()
          ..addAll(result.take(3));
      });
    }
  }

  double? _parseDouble(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return double.tryParse(trimmed);
  }

  Future<void> _pickPurchaseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchaseDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) {
      setState(() => _purchaseDate = picked);
    }
  }
}

class _RatingEditor extends StatelessWidget {
  const _RatingEditor({required this.label, required this.value, required this.onChanged, this.compact = false});

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: compact
              ? Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)
              : Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        SizedBox(height: compact ? 6 : 10),
        Container(
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: compact ? 6 : 10),
          decoration: BoxDecoration(
            color: const Color(0xFF19120E),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF5A4028)),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: BeerBottleRating(value: value, onChanged: onChanged, size: 18, spacing: 2),
          ),
        ),
      ],
    );
  }
}

class _FlavorSlotTile extends StatelessWidget {
  const _FlavorSlotTile({required this.flavorKey, this.onTap, this.width = 52, this.height = 62});

  final String? flavorKey;
  final VoidCallback? onTap;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final filled = flavorKey != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: filled ? const Color(0xFF241811) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: filled ? const Color(0xFFD1A14A) : const Color(0xFF6E6255),
            width: filled ? 1.6 : 1.0,
          ),
        ),
        child: filled
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
                      child: Image.asset(
                        'assets/flavor-profiles/$flavorKey.png',
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        cacheWidth: 250,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      flavorProfileLabel(flavorKey!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10, color: const Color(0xFFF3E2BF)),
                    ),
                  ),
                ],
              )
            : const Center(
                child: Icon(Icons.add_rounded, color: Color(0xFF6E6255)),
              ),
      ),
    );
  }
}

class _FlavorPickerSheet extends StatefulWidget {
  const _FlavorPickerSheet({required this.initial});

  final List<String> initial;

  @override
  State<_FlavorPickerSheet> createState() => _FlavorPickerSheetState();
}

class _FlavorPickerSheetState extends State<_FlavorPickerSheet> {
  late List<String> _current;

  @override
  void initState() {
    super.initState();
    _current = [...widget.initial.take(3)];
  }

  void _toggle(String key) {
    setState(() {
      if (_current.contains(key)) {
        _current.remove(key);
      } else if (_current.length < 3) {
        _current.add(key);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF140D09),
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 56,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Flavor profiles',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: const Color(0xFFF3E2BF)),
                ),
                const SizedBox(height: 6),
                Text(
                  'Pick up to 3 flavors for the front card.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFFE0C89C)),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Padding(
                        padding: EdgeInsets.only(right: i == 2 ? 0 : 10),
                        child: _FlavorSlotTile(
                          flavorKey: i < _current.length ? _current[i] : null,
                          onTap: i < _current.length ? () => _toggle(_current[i]) : null,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final key in availableFlavorProfiles)
                      InkWell(
                        onTap: () => _toggle(key),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: 64,
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                          decoration: BoxDecoration(
                            color: _current.contains(key) ? const Color(0xFF3A2A18) : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _current.contains(key) ? const Color(0xFFD1A14A) : const Color(0xFF5A4028),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                height: 44,
                                child: Image.asset(
                                  'assets/flavor-profiles/$key.png',
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.high,
                                  cacheWidth: 250,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                flavorProfileLabel(key),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      fontSize: 11,
                                      color: _current.contains(key) ? const Color(0xFFF3E2BF) : const Color(0xFFE0C89C),
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(_current),
                        child: Text('Done (${_current.length}/3)'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GuideTile extends StatelessWidget {
  const _GuideTile({required this.title, required this.items});

  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(20),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        collapsedIconColor: scheme.onSurfaceVariant,
        iconColor: scheme.onSurfaceVariant,
        title: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        subtitle: Text('Tap for quick meanings', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        children: [
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(item, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF18110D),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF5A4028)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _ImagePickerTile extends StatelessWidget {
  const _ImagePickerTile({
    required this.image,
    required this.onTap,
    required this.imageScale,
    required this.imageOffsetX,
    required this.imageOffsetY,
    required this.onImageTransformChanged,
    this.onResetImageTransform,
    this.onPreview,
  });

  final XFile? image;
  final VoidCallback onTap;
  final double imageScale;
  final double imageOffsetX;
  final double imageOffsetY;
  final void Function(double scale, double offsetX, double offsetY) onImageTransformChanged;
  final VoidCallback? onResetImageTransform;
  final VoidCallback? onPreview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: const Color(0xFF3A2417),
          border: Border.all(color: const Color(0xFF8E6A3B)),
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: 0.12),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFE7D2AD),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF8C6338)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: image == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset('assets/beer-icon.png', width: 44, height: 44, fit: BoxFit.contain, cacheWidth: 150),
                      const SizedBox(height: 8),
                      Text('Add photo', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: const Color(0xFF4A3423))),
                      const SizedBox(height: 4),
                      Text('Tap to capture', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: const Color(0xFF6A513B))),
                    ],
                  ),
                )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      _AdjustableImagePreview(
                        imagePath: image!.path,
                        scale: imageScale,
                        offsetX: imageOffsetX,
                        offsetY: imageOffsetY,
                        onChanged: onImageTransformChanged,
                      ),
                      const IgnorePointer(
                        child: Image(
                          image: AssetImage('assets/cards/shared/rectangle-photoframev2.png'),
                          fit: BoxFit.fill,
                        ),
                      ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                             begin: Alignment.topCenter,
                             end: Alignment.bottomCenter,
                             colors: [Colors.transparent, Colors.black.withValues(alpha: 0.45)],
                           ),
                         ),
                       ),
                       Positioned(
                         top: 6,
                         right: 6,
                         child: Column(
                           children: [
                             IconButton.filledTonal(
                               tooltip: 'Preview image',
                               onPressed: onPreview,
                               style: IconButton.styleFrom(minimumSize: const Size(30, 30), padding: EdgeInsets.zero),
                               icon: const Icon(Icons.zoom_out_map_rounded, size: 16),
                             ),
                             const SizedBox(height: 6),
                             IconButton.filledTonal(
                               tooltip: 'Reset image position',
                               onPressed: onResetImageTransform,
                               style: IconButton.styleFrom(minimumSize: const Size(30, 30), padding: EdgeInsets.zero),
                               icon: const Icon(Icons.center_focus_strong_rounded, size: 16),
                             ),
                           ],
                         ),
                       ),
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 8,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Drag / pinch to frame',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const Icon(Icons.edit_rounded, color: Colors.white, size: 14),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdjustableImagePreview extends StatefulWidget {
  const _AdjustableImagePreview({
    required this.imagePath,
    required this.scale,
    required this.offsetX,
    required this.offsetY,
    required this.onChanged,
  });

  final String imagePath;
  final double scale;
  final double offsetX;
  final double offsetY;
  final void Function(double scale, double offsetX, double offsetY) onChanged;

  @override
  State<_AdjustableImagePreview> createState() => _AdjustableImagePreviewState();
}

class _AdjustableImagePreviewState extends State<_AdjustableImagePreview> {
  late double _scale;
  late double _offsetX;
  late double _offsetY;
  double _gestureStartScale = 1.0;
  double _gestureStartOffsetX = 0.0;
  double _gestureStartOffsetY = 0.0;
  Offset? _gestureStartFocalPoint;

  @override
  void initState() {
    super.initState();
    _syncFromWidget();
  }

  @override
  void didUpdateWidget(covariant _AdjustableImagePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath ||
        oldWidget.scale != widget.scale ||
        oldWidget.offsetX != widget.offsetX ||
        oldWidget.offsetY != widget.offsetY) {
      _syncFromWidget();
    }
  }

  void _syncFromWidget() {
    _scale = widget.scale;
    _offsetX = widget.offsetX;
    _offsetY = widget.offsetY;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: (details) {
        _gestureStartScale = _scale;
        _gestureStartOffsetX = _offsetX;
        _gestureStartOffsetY = _offsetY;
        _gestureStartFocalPoint = details.localFocalPoint;
      },
      onScaleUpdate: (details) {
        final base = _gestureStartFocalPoint;
        if (base == null) return;
        final nextScale = (_gestureStartScale * details.scale).clamp(1.0, 3.0);
        final delta = details.localFocalPoint - base;
        final nextOffsetX = _gestureStartOffsetX + delta.dx;
        final nextOffsetY = _gestureStartOffsetY + delta.dy;
        setState(() {
          _scale = nextScale;
          _offsetX = nextOffsetX;
          _offsetY = nextOffsetY;
        });
        widget.onChanged(_scale, _offsetX, _offsetY);
      },
      child: ClipRect(
        child: Transform.translate(
          offset: Offset(_offsetX, _offsetY),
          child: Transform.scale(
            scale: _scale,
            child: Image.file(File(widget.imagePath), fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }
}
