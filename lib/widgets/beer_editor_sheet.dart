import 'dart:io';
import 'dart:math' as math;

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/utils/formatting.dart';
import 'package:beer_tracker/utils/layout.dart';
import 'package:beer_tracker/widgets/beer_bottle_rating.dart';
import 'package:beer_tracker/widgets/framed_photo.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:beer_tracker/widgets/image_preview_dialog.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// The editor's clock. Tests set a fixed time.
@visibleForTesting
DateTime Function() editorClock = DateTime.now;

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
  // Null on a new beer until its drinks are edited: its one drink then
  // follows the purchase date, or is "now" when saved.
  List<DateTime>? _drinks;
  bool _showAllDrinks = false;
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
    _productFormat = widget.initial?.productFormat ?? widget.settings.defaultProductFormat;
    _selectedFlavorProfiles = [...widget.initial?.flavorProfiles ?? const <String>[]];
    _sweetnessRating = widget.initial?.sweetnessRating ?? 5;
    _bitternessRating = widget.initial?.bitternessRating ?? 6;
    _bodyRating = widget.initial?.bodyRating ?? 6;
    _acidityRating = widget.initial?.acidityRating ?? 3;
    _overallRating = widget.initial?.overallRating ?? 7;
    _purchaseDate = widget.initial?.purchaseDate;
    // Sorted, so a hand-edited backup still lists newest first.
    _drinks = widget.initial == null ? null : ([...widget.initial!.drinkHistory]..sort());
    _imageScale = widget.initial?.imageScale ?? 1.0;
    _imageOffsetX = widget.initial?.imageOffsetX ?? 0.0;
    _imageOffsetY = widget.initial?.imageOffsetY ?? 0.0;
    if (widget.initial == null) {
      _applyDefaultPurchasePlace();
    }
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
      backgroundColor: const Color(0xFF151515),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const NeonIcon(NeonGlyph.camera),
              title: const Text('Take photo', style: TextStyle(fontFamily: _typewriter, color: _paper)),
              onTap: () async {
                Navigator.of(context).pop();
                await _pickImageFromSource(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const NeonIcon(NeonGlyph.gallery),
              title: const Text('Choose photo', style: TextStyle(fontFamily: _typewriter, color: _paper)),
              onTap: () async {
                Navigator.of(context).pop();
                await _pickImageFromSource(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const NeonIcon(NeonGlyph.close, tone: NeonTone.purple),
              title: const Text('Cancel', style: TextStyle(fontFamily: _typewriter, color: _paper)),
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

  /// A plain message over the sheet (a snack bar would sit behind it).
  Future<void> _showProblem(String title, String message) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))],
        ),
      );

  /// The number fields holding something that is not a plain number.
  List<String> get _invalidNumberFields => [
        for (final (label, controller) in [
          ('ABV', _abvController),
          ('IBU', _ibuController),
          ('Price per unit', _pricePerUnitController),
          ('Total cost', _totalCostController),
        ])
          if (controller.text.trim().isNotEmpty && parseNumberInput(controller.text) == null) label,
      ];

  Future<void> _save() async {
    if (_saving) return;
    final invalid = _invalidNumberFields;
    if (invalid.isNotEmpty) {
      await _showProblem('Check these numbers', '${invalid.join(', ')}: use a plain number like 6.5, or leave it empty.');
      return;
    }
    setState(() => _saving = true);
    final purchaseLocation = _usesCustomPurchaseLocation ? _purchaseLocationController.text : '';
    try {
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
          abv: parseNumberInput(_abvController.text),
          ibu: parseNumberInput(_ibuController.text),
          notes: _notesController.text,
          flavorProfiles: _selectedFlavorProfiles,
          purchaseLocationType: _purchaseLocationType,
          purchaseLocation: purchaseLocation,
          purchaseDate: _purchaseDate,
          productFormat: _productFormat,
          pricePerUnit: parseNumberInput(_pricePerUnitController.text),
          totalCost: parseNumberInput(_totalCostController.text),
          image: _image,
          drinkHistory: _drinks ?? [_purchaseDate ?? editorClock()],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      await _showProblem('Could not save this beer', 'Nothing was changed. $error');
      return;
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  /// Pops the sheet with `true` once the beer is deleted.
  Future<void> _confirmDelete() async {
    final beer = widget.initial!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete beer?'),
        content: Text("Delete ${beer.title}? Its drinks and photo go with it. This can't be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.repository.deleteBeer(beer.id);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      await _showProblem('Could not delete this beer', '$error');
      return;
    }
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  bool get _usesCustomPurchaseLocation =>
      _purchaseSelection == _customPurchaseSelection || _purchaseSelection.startsWith(savedPurchaseSelectionPrefix);

  bool get _canSaveCustomPurchaseLocation {
    if (_purchaseSelection != _customPurchaseSelection) return false;
    final trimmed = _purchaseLocationController.text.trim();
    if (trimmed.isEmpty) return false;
    return !widget.settings.customPurchaseLocations.any((item) => item.toLowerCase() == trimmed.toLowerCase());
  }

  /// Settings' "Bought at" default for new beers, set up so that
  /// [_resolveInitialPurchaseSelection] picks it. A saved place that has since
  /// been deleted leaves the default (Custom, empty).
  void _applyDefaultPurchasePlace() {
    final preset = widget.settings.defaultPurchaseSelection;
    if (preset == null) return;
    if (preset.startsWith(savedPurchaseSelectionPrefix)) {
      final place = preset.substring(savedPurchaseSelectionPrefix.length);
      if (widget.settings.customPurchaseLocations.contains(place)) {
        _purchaseLocationController.text = place;
      }
      return;
    }
    for (final type in purchasePlaceTypes) {
      if (preset == purchaseSelectionForType(type)) {
        _purchaseLocationType = type;
      }
    }
  }

  String _resolveInitialPurchaseSelection() {
    final existingLocation = _purchaseLocationController.text.trim();
    if (existingLocation.isNotEmpty) {
      for (final saved in widget.settings.customPurchaseLocations) {
        if (saved.toLowerCase() == existingLocation.toLowerCase()) {
          _purchaseLocationController.text = saved;
          return purchaseSelectionForSaved(saved);
        }
      }
      return _customPurchaseSelection;
    }
    return switch (_purchaseLocationType) {
      PurchaseLocationType.bottleShop || PurchaseLocationType.pub || PurchaseLocationType.brewery =>
        purchaseSelectionForType(_purchaseLocationType),
      PurchaseLocationType.bar => () {
          _purchaseLocationController.text = PurchaseLocationType.bar.label;
          return _customPurchaseSelection;
        }(),
      _ => _customPurchaseSelection,
    };
  }

  List<DropdownMenuItem<String>> _purchaseSelectionItems() {
    return [
      for (final type in purchasePlaceTypes) DropdownMenuItem(value: purchaseSelectionForType(type), child: Text(type.label)),
      const DropdownMenuItem(value: _customPurchaseSelection, child: Text('Custom')),
      ...widget.settings.customPurchaseLocations
          .map((item) => DropdownMenuItem(value: purchaseSelectionForSaved(item), child: Text(item))),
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
      if (value.startsWith(savedPurchaseSelectionPrefix)) {
        _purchaseLocationType = PurchaseLocationType.other;
        _purchaseLocationController.text = value.substring(savedPurchaseSelectionPrefix.length);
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
      _purchaseSelection = purchaseSelectionForSaved(savedValue);
    });
  }

  @override
  Widget build(BuildContext context) {
    final image = _image ?? (widget.initial?.imagePath.isNotEmpty == true ? XFile(widget.initial!.imagePath) : null);

    return SafeArea(
      child: Theme(
        data: _editorTheme(Theme.of(context)),
        child: _GrungeSheetFrame(
          child: Padding(
            padding: EdgeInsets.only(
              left: 12,
              right: 12,
              top: 12,
              bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _DragHandle(),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SprayHeader(widget.initial == null ? 'Add beer' : 'Edit beer', tone: NeonTone.purple, height: 50),
                  ),
                  const SizedBox(height: 8),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'Mount the label, jot the notes, and score the pour.',
                      style: TextStyle(fontFamily: _typewriter, fontSize: 14, height: 1.3, color: _paper),
                    ),
                  ),
                  const SizedBox(height: 14),
                  GrungePanel(
                    title: 'Beer',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _titleController,
                          maxLength: beerTitleMaxLength,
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
                              _NeonChoiceChip(
                                label: type.label,
                                selected: _type == type,
                                onSelected: () => setState(() => _type = type),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  GrungePanel(
                    title: 'Label & specs',
                    tone: NeonTone.purple,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 118,
                          child: Column(
                            children: [
                              AspectRatio(
                                aspectRatio: photoFrameWidth / photoFrameHeight,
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
                              // Under the frame, not on the photo: the frame's
                              // window is too narrow for it.
                              if (image != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    defaultTargetPlatform == TargetPlatform.android ? 'Drag / pinch to frame' : 'Drag / scroll to frame',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontFamily: _typewriter, fontSize: 11, color: _muted),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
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
                                maxLength: beerNotesMaxLength,
                                maxLines: 1,
                                decoration: const InputDecoration(
                                  labelText: 'Notes',
                                  hintText: 'Up to $beerNotesMaxLength characters for the card.',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  GrungePanel(
                    title: 'Ratings',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _RatingEditor(label: 'Sweetness', value: _sweetnessRating, onChanged: (value) => setState(() => _sweetnessRating = value)),
                        const SizedBox(height: 8),
                        _RatingEditor(label: 'Bitterness', value: _bitternessRating, onChanged: (value) => setState(() => _bitternessRating = value)),
                        const SizedBox(height: 8),
                        _RatingEditor(label: 'Body', value: _bodyRating, onChanged: (value) => setState(() => _bodyRating = value)),
                        const SizedBox(height: 8),
                        _RatingEditor(label: 'Acidity', value: _acidityRating, onChanged: (value) => setState(() => _acidityRating = value)),
                        const SizedBox(height: 8),
                        _RatingEditor(label: 'Overall', value: _overallRating, onChanged: (value) => setState(() => _overallRating = value), highlight: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  GrungePanel(
                    title: 'Flavors',
                    tone: NeonTone.purple,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < 3; i++)
                              Padding(
                                padding: EdgeInsets.only(right: i == 2 ? 0 : 10),
                                child: _FlavorSlotTile(
                                  flavorKey: i < _selectedFlavorProfiles.length ? _selectedFlavorProfiles[i] : null,
                                  onTap: i < _selectedFlavorProfiles.length
                                      ? () => setState(() => _selectedFlavorProfiles.removeAt(i))
                                      : null,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: NeonButton(
                            label: 'Choose',
                            glyph: NeonGlyph.add,
                            tone: NeonTone.purple,
                            onPressed: _openFlavorPicker,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const _GuideTile(
                    title: 'Quick guide',
                    items: [
                      'Sweetness: how sweet or caramel-like it tastes.',
                      'Bitterness: hop bite and dry finish.',
                      'Body: how thick, heavy, or full it feels.',
                      'Acidity: tart, bright, or tangy edge.',
                    ],
                  ),
                  const SizedBox(height: 12),
                  GrungePanel(
                    title: 'Purchase details',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          key: ValueKey(_purchaseSelection),
                          // ignore: deprecated_member_use
                          value: _purchaseSelection,
                          style: _fieldText,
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
                              child: NeonButton(
                                label: 'Save to list',
                                glyph: NeonGlyph.add,
                                tone: NeonTone.purple,
                                onPressed: _saveCustomPurchaseLocation,
                              ),
                            ),
                          ],
                        ],
                        const SizedBox(height: 14),
                        DropdownButtonFormField<ProductFormat>(
                          // ignore: deprecated_member_use
                          value: _productFormat,
                          style: _fieldText,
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
                            const SizedBox(width: 10),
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
                        NeonButton(
                          label: _purchaseDate == null ? 'Set purchase date' : formatDay(context, _purchaseDate!),
                          glyph: NeonGlyph.calendar,
                          tone: NeonTone.purple,
                          expand: true,
                          onPressed: _pickPurchaseDate,
                        ),
                        if (_purchaseDate != null) ...[
                          const SizedBox(height: 8),
                          // The time sits here, not on the button, so narrow phones fit the date.
                          Row(
                            children: [
                              TextButton(
                                onPressed: _pickPurchaseTime,
                                child: Text(
                                  hasTimeOfDay(_purchaseDate!) ? 'At ${formatTime(context, _purchaseDate!)}' : 'Add time',
                                ),
                              ),
                              const Spacer(),
                              TextButton(onPressed: () => setState(() => _purchaseDate = null), child: const Text('Clear date')),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildDrinksPanel(context),
                  const SizedBox(height: 20),
                  NeonButton(
                    label: _saving ? 'Saving...' : 'Save beer',
                    glyph: NeonGlyph.save,
                    filled: true,
                    expand: true,
                    busy: _saving,
                    onPressed: _save,
                  ),
                  if (widget.initial != null) ...[
                    const SizedBox(height: 12),
                    NeonButton(
                      label: 'Delete beer',
                      glyph: NeonGlyph.close,
                      tone: NeonTone.purple,
                      expand: true,
                      onPressed: _saving ? null : _confirmDelete,
                    ),
                  ],
                ],
              ),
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
      backgroundColor: Colors.transparent,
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

  // Like the back of the card: the newest five until "Show all".
  static const _drinksShownFolded = 5;

  Widget _buildDrinksPanel(BuildContext context) {
    final following = _drinks == null;
    final drinks = (_drinks ?? [_purchaseDate ?? editorClock()]).reversed.toList();
    final shown = _showAllDrinks ? drinks : drinks.take(_drinksShownFolded).toList();
    final count = drinks.length;
    return GrungePanel(
      title: 'Drinks',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            count == 0 ? 'No drinks yet' : count == 1 ? '1 drink' : '$count drinks',
            style: _fieldText,
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < shown.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  const NeonIcon(NeonGlyph.clock, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      following
                          ? (_purchaseDate == null ? 'Today, when you save' : '${formatDateTime(context, _purchaseDate)} (purchase date)')
                          : formatDateTime(context, shown[i]),
                      style: _fieldText,
                    ),
                  ),
                  NeonIconButton(
                    glyph: NeonGlyph.close,
                    tone: NeonTone.purple,
                    size: 22,
                    tooltip: 'Remove drink',
                    onPressed: () => _removeDrink(newestFirstIndex: i),
                  ),
                ],
              ),
            ),
          if (count > _drinksShownFolded)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _showAllDrinks = !_showAllDrinks),
                child: Text(_showAllDrinks ? 'Show fewer' : 'Show all $count'),
              ),
            ),
          const SizedBox(height: 8),
          NeonButton(
            label: 'Add a past drink',
            glyph: NeonGlyph.drink,
            tone: NeonTone.purple,
            expand: true,
            onPressed: _addPastDrink,
          ),
        ],
      ),
    );
  }

  /// The drinks to edit; on a new beer this fixes its first drink to the date
  /// it currently shows.
  List<DateTime> _editableDrinks() => _drinks ??= [_purchaseDate ?? editorClock()];

  // By position: drinks added with just a day can share a time.
  void _removeDrink({required int newestFirstIndex}) {
    setState(() {
      final drinks = _editableDrinks();
      drinks.removeAt(drinks.length - 1 - newestFirstIndex);
    });
  }

  /// Picks the day, then the time (Skip keeps just the day). A time still to
  /// come today is refused.
  Future<void> _addPastDrink() async {
    final now = editorClock();
    final day = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: 'When did you have it?',
    );
    if (day == null || !mounted) {
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
      helpText: 'Drink time (optional)',
      cancelText: 'Skip',
    );
    if (!mounted) {
      return;
    }
    final when = time == null ? day : DateTime(day.year, day.month, day.day, time.hour, time.minute);
    if (when.isAfter(now)) {
      await _showProblem('That time is still to come', 'Pick a time that has passed, or Skip to log just the day.');
      return;
    }
    setState(() => _editableDrinks()
      ..add(when)
      ..sort());
  }

  /// Picks the day (today at the latest), then the time. Skipping the time
  /// keeps the day (and any time it already had, unless that is still to come).
  Future<void> _pickPurchaseDate() async {
    final now = editorClock();
    final firstDate = DateTime(2000);
    final current = _purchaseDate;
    final day = await showDatePicker(
      context: context,
      // An older beer may hold a date outside the range; start inside it.
      initialDate: current == null || current.isAfter(now)
          ? now
          : current.isBefore(firstDate)
              ? firstDate
              : current,
      firstDate: firstDate,
      lastDate: now,
    );
    if (day == null || !mounted) {
      return;
    }
    final withOldTime = current != null && hasTimeOfDay(current) ? DateTime(day.year, day.month, day.day, current.hour, current.minute) : day;
    setState(() => _purchaseDate = withOldTime.isAfter(now) ? day : withOldTime);
    await _pickPurchaseTime();
  }

  Future<void> _pickPurchaseTime() async {
    final current = _purchaseDate;
    if (current == null) {
      return;
    }
    final now = editorClock();
    final time = await showTimePicker(
      context: context,
      initialTime: hasTimeOfDay(current) ? TimeOfDay.fromDateTime(current) : TimeOfDay.fromDateTime(now),
      helpText: 'Purchase time (optional)',
      cancelText: 'Skip',
    );
    if (time == null || !mounted) {
      return;
    }
    final picked = DateTime(current.year, current.month, current.day, time.hour, time.minute);
    if (picked.isAfter(now)) {
      await _showProblem('That time is still to come', 'Pick a time that has passed, or Skip to keep just the day.');
      return;
    }
    setState(() => _purchaseDate = picked);
  }
}

const String _typewriter = 'Special Elite';

/// Off-white body text on the dark boards.
const Color _paper = Color(0xFFEDEDE6);

/// Secondary text and idle outlines.
const Color _muted = Color(0xFFA9A9A2);
const Color _edge = Color(0xFF4A4A46);

/// Same face and size as text typed into the fields.
const TextStyle _fieldText = TextStyle(fontFamily: _typewriter, fontSize: 16, color: _paper);

/// Fill for inputs and tiles sitting on a cracked board.
const Color _ink = Color(0xE6101010);

/// Lighter purple for small text, where the spray purple is too dark to read.
const Color _purpleText = Color(0xFFC79BFF);

/// Neon inputs, chips and menus for everything inside the editor sheets.
ThemeData _editorTheme(ThemeData base) {
  final green = NeonTone.green.color;
  final purple = NeonTone.purple.color;
  OutlineInputBorder border(Color color, [double width = 1.4]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );

  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(
      primary: green,
      onPrimary: NeonTone.green.onColor,
      secondary: purple,
      onSecondary: NeonTone.purple.onColor,
      tertiary: green,
      onSurface: _paper,
      onSurfaceVariant: _muted,
      outline: _edge,
      outlineVariant: _edge,
    ),
    canvasColor: const Color(0xFF151515),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: green,
      selectionColor: green.withValues(alpha: 0.35),
      selectionHandleColor: green,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: _ink,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      labelStyle: const TextStyle(fontFamily: _typewriter, color: _muted),
      floatingLabelStyle: TextStyle(fontFamily: _typewriter, color: green),
      hintStyle: TextStyle(fontFamily: _typewriter, color: _muted.withValues(alpha: 0.7)),
      counterStyle: const TextStyle(fontFamily: _typewriter, fontSize: 11, color: _muted),
      border: border(_edge),
      enabledBorder: border(_edge),
      focusedBorder: border(green, 2),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: _purpleText,
        textStyle: const TextStyle(fontFamily: _typewriter, fontSize: 14),
      ),
    ),
    expansionTileTheme: ExpansionTileThemeData(
      iconColor: green,
      collapsedIconColor: _muted,
      shape: const Border(),
      collapsedShape: const Border(),
    ),
  );
}

/// Cement wall behind the sheet with a neon top edge, like the home shelf.
class _GrungeSheetFrame extends StatelessWidget {
  const _GrungeSheetFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.vertical(top: Radius.circular(28));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border(top: BorderSide(color: NeonTone.green.color, width: 2)),
        boxShadow: [BoxShadow(color: NeonTone.green.color.withValues(alpha: 0.25), blurRadius: 18)],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: GrungeBackground(
          dim: 0.35,
          // Transparent Material so ink, ListTiles and ExpansionTiles paint
          // above the cement instead of behind it.
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
    );
  }
}

class _DragHandle extends StatelessWidget {
  const _DragHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 56,
        height: 5,
        decoration: BoxDecoration(
          color: NeonTone.green.color.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

class _NeonChoiceChip extends StatelessWidget {
  const _NeonChoiceChip({required this.label, required this.selected, required this.onSelected});

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final green = NeonTone.green.color;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onSelected(),
      backgroundColor: const Color(0xFF161616),
      selectedColor: green,
      side: BorderSide(color: selected ? green : _edge, width: 1.4),
      labelStyle: TextStyle(
        fontFamily: _typewriter,
        fontWeight: FontWeight.w700,
        color: selected ? NeonTone.green.onColor : _paper,
      ),
    );
  }
}

class _RatingEditor extends StatelessWidget {
  const _RatingEditor({required this.label, required this.value, required this.onChanged, this.highlight = false});

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  /// Outlines the row in neon, for the headline score.
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final green = NeonTone.green.color;
    return Row(
      children: [
        SizedBox(
          width: 96,
          // Long labels (BITTERNESS) shrink to fit the slot instead of truncating.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label.toUpperCase(),
              semanticsLabel: label,
              maxLines: 1,
              style: TextStyle(
                fontFamily: stencilFontFamily,
                fontFamilyFallback: stencilFontFallback,
                fontSize: 14,
                letterSpacing: 1,
                color: highlight ? green : _paper,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: _ink,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: highlight ? green : _edge, width: highlight ? 1.6 : 1.2),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: BeerBottleRating(value: value, onChanged: onChanged, size: 19, spacing: 2),
            ),
          ),
        ),
      ],
    );
  }
}

class _FlavorSlotTile extends StatelessWidget {
  const _FlavorSlotTile({required this.flavorKey, this.onTap});

  static const double width = 64;
  static const double height = 76;

  final String? flavorKey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final filled = flavorKey != null;
    final green = NeonTone.green.color;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: _ink,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: filled ? green : _edge, width: filled ? 1.8 : 1.2),
          boxShadow: filled ? [BoxShadow(color: green.withValues(alpha: 0.25), blurRadius: 10)] : null,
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
                    padding: const EdgeInsets.fromLTRB(3, 0, 3, 4),
                    child: Text(
                      flavorProfileLabel(flavorKey!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: _typewriter, fontSize: 10, color: _paper),
                    ),
                  ),
                ],
              )
            : const Center(
                child: Opacity(opacity: 0.7, child: NeonIcon(NeonGlyph.add, tone: NeonTone.purple, size: 24)),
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
    final green = NeonTone.green.color;
    return SafeArea(
      child: Theme(
        data: _editorTheme(Theme.of(context)),
        child: _GrungeSheetFrame(
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _DragHandle(),
                  const SizedBox(height: 14),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: SprayHeader('Flavor profiles', tone: NeonTone.purple, height: 46),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Pick up to 3 flavors for the front card.',
                    style: TextStyle(fontFamily: _typewriter, fontSize: 14, color: _paper),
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
                  const NeonDivider(margin: EdgeInsets.symmetric(vertical: 14)),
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
                              color: _current.contains(key) ? const Color(0xFF1E2608) : _ink,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _current.contains(key) ? green : _edge,
                                width: _current.contains(key) ? 1.8 : 1.2,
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
                                  style: TextStyle(
                                    fontFamily: _typewriter,
                                    fontSize: 11,
                                    color: _current.contains(key) ? green : _paper,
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
                        child: NeonButton(
                          label: 'Cancel',
                          tone: NeonTone.purple,
                          expand: true,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: NeonButton(
                          label: 'Done ${_current.length} of 3',
                          filled: true,
                          expand: true,
                          onPressed: () => Navigator.of(context).pop(_current),
                        ),
                      ),
                    ],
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

class _GuideTile extends StatelessWidget {
  const _GuideTile({required this.title, required this.items});

  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _ink,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _edge, width: 1.2),
      ),
      // ExpansionTile builds a ListTile, which must paint on its own Material
      // rather than behind the coloured box above.
      child: Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          leading: const NeonIcon(NeonGlyph.tune, size: 24),
          title: Text(
            title.toUpperCase(),
            semanticsLabel: title,
            style: const TextStyle(fontFamily: stencilFontFamily, fontFamilyFallback: stencilFontFallback, fontSize: 15, letterSpacing: 1, color: _paper),
          ),
          subtitle: Text('$tapWordCapitalized for quick meanings', style: const TextStyle(fontFamily: _typewriter, fontSize: 12, color: _muted)),
          children: [
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(item, style: const TextStyle(fontFamily: _typewriter, fontSize: 13, height: 1.3, color: _paper)),
                ),
              ),
            ),
          ],
        ),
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
    final purple = NeonTone.purple.color;
    final green = NeonTone.green.color;
    // Touch area matches the 30px button, not the 48px default: on the narrow
    // photo tile the default targets covered half the photo and ate drags.
    final overlayButton = IconButton.styleFrom(
      minimumSize: const Size(30, 30),
      fixedSize: const Size(30, 30),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: EdgeInsets.zero,
      backgroundColor: const Color(0xD9101010),
      foregroundColor: green,
      side: BorderSide(color: green.withValues(alpha: 0.7)),
    );

    final current = image;
    if (current == null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: const Color(0xFF0C0C0C),
            border: Border.all(color: purple, width: 2),
            boxShadow: [BoxShadow(color: purple.withValues(alpha: 0.35), blurRadius: 14)],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF181818),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _edge),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset('assets/beer-icon.png', width: 48, height: 48, fit: BoxFit.contain, cacheWidth: 150),
                        const SizedBox(height: 8),
                        Text(
                          'ADD PHOTO',
                          semanticsLabel: 'Add photo',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontFamily: stencilFontFamily, fontFamilyFallback: stencilFontFallback, fontSize: 15, letterSpacing: 1, color: green),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          defaultTargetPlatform == TargetPlatform.android ? 'Tap to capture' : 'Click to choose',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontFamily: _typewriter, fontSize: 11, color: _muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Drawn like the card's photo frame: the frame art fills the tile and the
    // photo shows through its window, so this is exactly the card's crop.
    return InkWell(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final insetX = constraints.maxWidth * photoFrameInset / photoFrameWidth;
          final insetY = constraints.maxHeight * photoFrameInset / photoFrameHeight;
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                key: const ValueKey('photo-window'),
                left: insetX,
                top: insetY,
                right: insetX,
                bottom: insetY,
                child: ClipRRect(
                  // The card rounds the photo 4 units of the 180-unit frame.
                  borderRadius: BorderRadius.circular(constraints.maxWidth * 4 / photoFrameWidth),
                  child: _AdjustableImagePreview(
                    imagePath: current.path,
                    scale: imageScale,
                    offsetX: imageOffsetX,
                    offsetY: imageOffsetY,
                    onChanged: onImageTransformChanged,
                    onTap: onTap,
                  ),
                ),
              ),
              const IgnorePointer(child: Image(key: ValueKey('photo-frame'), image: AssetImage(photoFrameAsset), fit: BoxFit.fill)),
              Positioned(
                top: insetY + 4,
                right: insetX + 4,
                child: Column(
                  children: [
                    IconButton(
                      tooltip: 'Preview image',
                      onPressed: onPreview,
                      style: overlayButton,
                      icon: const Icon(Icons.zoom_out_map_rounded, size: 16),
                    ),
                    const SizedBox(height: 6),
                    IconButton(
                      tooltip: 'Reset image position',
                      onPressed: onResetImageTransform,
                      style: overlayButton,
                      icon: const Icon(Icons.center_focus_strong_rounded, size: 16),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Drag / pinch to frame the photo. [offsetX]/[offsetY] are the photo's
/// alignment in its frame (-1..1, see [FramedPhoto]), so the card shows the
/// same framing at its own size.
class _AdjustableImagePreview extends StatefulWidget {
  const _AdjustableImagePreview({
    required this.imagePath,
    required this.scale,
    required this.offsetX,
    required this.offsetY,
    required this.onChanged,
    this.onTap,
  });

  final String imagePath;
  final double scale;
  final double offsetX;
  final double offsetY;
  final void Function(double scale, double offsetX, double offsetY) onChanged;

  /// A tap that doesn't move the photo (e.g. to pick another one).
  final VoidCallback? onTap;

  @override
  State<_AdjustableImagePreview> createState() => _AdjustableImagePreviewState();
}

class _AdjustableImagePreviewState extends State<_AdjustableImagePreview> {
  late double _scale;
  late Offset _alignment;
  Size? _imageSize;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  // Current gesture.
  double _gestureStartScale = 1.0;
  Offset _lastFocalPoint = Offset.zero;
  bool _gestureActive = false;
  double _travel = 0;
  int _maxPointers = 0;

  FileImage get _provider => FileImage(File(widget.imagePath));

  @override
  void initState() {
    super.initState();
    _syncFromWidget();
    _resolveImageSize();
  }

  @override
  void didUpdateWidget(covariant _AdjustableImagePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath) {
      _resolveImageSize();
    }
    if (oldWidget.imagePath != widget.imagePath ||
        oldWidget.scale != widget.scale ||
        oldWidget.offsetX != widget.offsetX ||
        oldWidget.offsetY != widget.offsetY) {
      _syncFromWidget();
    }
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  void _syncFromWidget() {
    _scale = clampFramedPhotoScale(widget.scale);
    final alignment = framedPhotoAlignment(widget.offsetX, widget.offsetY);
    _alignment = Offset(alignment.x, alignment.y);
  }

  // Panning needs the photo's pixel size to know how far it can move.
  void _resolveImageSize() {
    _stopListening();
    _imageSize = null;
    final stream = _provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) {
        if (!mounted) return;
        setState(() => _imageSize = Size(info.image.width.toDouble(), info.image.height.toDouble()));
      },
      onError: (error, stackTrace) {},
    );
    stream.addListener(listener);
    _imageStream = stream;
    _imageListener = listener;
  }

  void _stopListening() {
    final listener = _imageListener;
    if (listener != null) {
      _imageStream?.removeListener(listener);
    }
    _imageStream = null;
    _imageListener = null;
  }

  void _onScaleStart(ScaleStartDetails details) {
    if (!_gestureActive) {
      _gestureActive = true;
      _travel = 0;
      _maxPointers = 0;
    }
    // Also runs when a finger is added or lifted mid-gesture; restart from here
    // so the photo doesn't jump.
    _maxPointers = math.max(_maxPointers, details.pointerCount);
    _gestureStartScale = _scale;
    _lastFocalPoint = details.localFocalPoint;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    _maxPointers = math.max(_maxPointers, details.pointerCount);
    final delta = details.localFocalPoint - _lastFocalPoint;
    _lastFocalPoint = details.localFocalPoint;
    _travel += delta.distance;
    final nextScale = clampFramedPhotoScale(_gestureStartScale * details.scale);
    final frame = context.size;
    final imageSize = _imageSize;
    final nextAlignment = frame == null || imageSize == null
        ? _alignment
        : panFramedPhoto(frame: frame, image: imageSize, scale: nextScale, alignment: _alignment, delta: delta);
    if (nextScale == _scale && nextAlignment == _alignment) return;
    setState(() {
      _scale = nextScale;
      _alignment = nextAlignment;
    });
    widget.onChanged(_scale, _alignment.dx, _alignment.dy);
  }

  // A mouse has no pinch, so its wheel zooms. Registering claims the event,
  // so the editor sheet doesn't scroll as well.
  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (resolved) {
      final scroll = resolved as PointerScrollEvent;
      final nextScale = clampFramedPhotoScale(_scale * math.exp(-scroll.scrollDelta.dy / 400));
      if (nextScale == _scale) return;
      setState(() => _scale = nextScale);
      widget.onChanged(_scale, _alignment.dx, _alignment.dy);
    });
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (details.pointerCount > 0) return; // Fingers still down.
    _gestureActive = false;
    if (_maxPointers <= 1 && _travel < kTouchSlop) {
      widget.onTap?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerSignal: _onPointerSignal,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          _EagerScaleGestureRecognizer: GestureRecognizerFactoryWithHandlers<_EagerScaleGestureRecognizer>(
            _EagerScaleGestureRecognizer.new,
            (recognizer) => recognizer
              ..onStart = _onScaleStart
              ..onUpdate = _onScaleUpdate
              ..onEnd = _onScaleEnd,
          ),
        },
        child: FramedPhoto(image: _provider, scale: _scale, alignX: _alignment.dx, alignY: _alignment.dy),
      ),
    );
  }
}

/// Claims every touch that starts on the photo, so the editor sheet's scroll
/// view can't take vertical drags meant for moving the photo.
class _EagerScaleGestureRecognizer extends ScaleGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
