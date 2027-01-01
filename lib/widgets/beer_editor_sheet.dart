import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:beer_tracker/models/beer_entry.dart';
import 'package:beer_tracker/services/app_settings.dart';
import 'package:beer_tracker/services/beer_repository.dart';
import 'package:beer_tracker/utils/formatting.dart';
import 'package:beer_tracker/widgets/beer_card_colors.dart';
import 'package:beer_tracker/widgets/beer_label_card.dart';
import 'package:beer_tracker/widgets/flavor_picker_sheet.dart';
import 'package:beer_tracker/widgets/framed_photo.dart';
import 'package:beer_tracker/widgets/grunge/grunge.dart';
import 'package:beer_tracker/widgets/image_preview_dialog.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:beer_tracker/widgets/grunge/board_dialog.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// The editor's clock. Tests set a fixed time.
@visibleForTesting
DateTime Function() editorClock = DateTime.now;

class BeerEditorSheet extends StatefulWidget {
  const BeerEditorSheet({super.key, required this.repository, required this.settings, this.initial, this.draft});

  final BeerRepository repository;
  final AppSettings settings;
  final BeerEntry? initial;

  /// What was filled in when Android ended the app, to carry on with.
  final Map<String, dynamic>? draft;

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
  bool _onBack = false;
  bool _updating = false;

  /// The card as it was opened, to tell whether anything was changed.
  late final String _untouched;
  bool _draftKept = false;

  /// The camera or gallery is open, or was when Android ended the app.
  bool _awaitingPhoto = false;
  Timer? _lostPhotoTimer;
  late final AppLifecycleListener _lifecycle;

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
    _untouched = jsonEncode(_toDraft());
    if (widget.draft != null) {
      _draftKept = true;
      _applyDraft(widget.draft!);
      if (widget.draft!['awaitingPhoto'] == true && defaultTargetPlatform == TargetPlatform.android) {
        _awaitingPhoto = true;
        _findLostPhoto();
      }
    }
    _lifecycle = AppLifecycleListener(onHide: () {
      // Kept once, it must stay up to date.
      if ((_changed || _draftKept) && !_saving) _keepDraft();
    });
    for (final controller in _controllers) {
      controller.addListener(_typed);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _lostPhotoTimer?.cancel();
    if (_draftKept) {
      widget.repository.clearEditorDraft().ignore();
      widget.repository.clearPickedCopies().ignore();
    }
    _revision.dispose();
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

  bool get _changed => jsonEncode(_toDraft()) != _untouched;

  Future<void> _keepDraft() {
    _draftKept = true;
    return widget.repository.saveEditorDraft({..._toDraft(), 'awaitingPhoto': _awaitingPhoto});
  }

  /// Fetches the photo that was taken or chosen while the app was gone.
  /// Android may still be handing it over when the card opens again, so this
  /// keeps asking for a while, errors included. A cancelled camera never answers.
  Future<void> _findLostPhoto([int tries = 60]) async {
    XFile? photo;
    try {
      photo = (await ImagePicker().retrieveLostData()).file;
    } on Exception {
      // Perhaps still being written.
    }
    if (!mounted || !_awaitingPhoto || _saving) return;
    if (photo == null && tries > 1) {
      _lostPhotoTimer = Timer(const Duration(milliseconds: 250), () => _findLostPhoto(tries - 1));
      return;
    }
    _awaitingPhoto = false;
    if (photo != null) {
      _update(() {
        _image = photo;
        _resetImageTransform();
      });
    }
  }

  /// Everything filled in so far, as typed.
  Map<String, dynamic> _toDraft() => {
        'beerId': widget.initial?.id,
        'text': [for (final controller in _controllers) controller.text],
        'type': _type.name,
        'purchaseLocationType': _purchaseLocationType.name,
        'purchaseSelection': _purchaseSelection,
        'productFormat': _productFormat.name,
        'flavors': _selectedFlavorProfiles,
        'scores': [_sweetnessRating, _bitternessRating, _bodyRating, _acidityRating, _overallRating],
        'purchaseDate': _purchaseDate?.toIso8601String(),
        'drinks': _drinks?.map((when) => when.toIso8601String()).toList(),
        'photo': _image?.path,
        'photoFrame': [_imageScale, _imageOffsetX, _imageOffsetY],
      };

  /// Fills the card from [_toDraft]'s map. Anything missing or unknown (an
  /// older version's draft) keeps the value it has.
  void _applyDraft(Map<String, dynamic> draft) {
    final text = draft['text'];
    if (text is List && text.length == _controllers.length && text.every((item) => item is String)) {
      for (final (i, controller) in _controllers.indexed) {
        controller.text = text[i] as String;
      }
    }
    _type = BeerType.values.asNameMap()[draft['type']] ?? _type;
    _purchaseLocationType = PurchaseLocationType.values.asNameMap()[draft['purchaseLocationType']] ?? _purchaseLocationType;
    _productFormat = ProductFormat.values.asNameMap()[draft['productFormat']] ?? _productFormat;
    final place = draft['purchaseSelection'];
    if (_purchaseSelectionItems().any((item) => item.value == place)) {
      _purchaseSelection = place as String;
    }
    final flavors = draft['flavors'];
    if (flavors is List) {
      _selectedFlavorProfiles
        ..clear()
        ..addAll(flavors.whereType<String>());
    }
    final scores = draft['scores'];
    if (scores is List && scores.length == 5 && scores.every((item) => item is int)) {
      for (final (i, score) in BeerScore.values.indexed) {
        _applyScore(score, scores[i] as int);
      }
    }
    if (draft.containsKey('purchaseDate')) {
      _purchaseDate = DateTime.tryParse('${draft['purchaseDate']}');
    }
    final drinks = draft['drinks'];
    if (drinks is List) {
      _drinks = [for (final when in drinks) DateTime.tryParse('$when')].nonNulls.toList();
    }
    final photo = draft['photo'];
    if (photo is String) {
      // Gone if Android cleared the cache; its framing is no use without it.
      if (!File(photo).existsSync()) return;
      _image = XFile(photo);
    }
    final frame = draft['photoFrame'];
    if (frame is List && frame.length == 3 && frame.every((item) => item is num)) {
      _imageScale = (frame[0] as num).toDouble();
      _imageOffsetX = (frame[1] as num).toDouble();
      _imageOffsetY = (frame[2] as num).toDouble();
    }
  }

  /// Back, Cancel or a tap beside the sheet on a card with changes.
  Future<void> _askToDiscard() async {
    final isNew = widget.initial == null;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => BoardDialog(
        title: isNew ? 'Throw this card away?' : 'Undo your changes?',
        danger: true,
        content: Text(isNew ? "This beer isn't saved yet." : "Your changes to this beer aren't saved yet."),
        actions: [
          PaintStrip(label: 'Keep editing', paint: StripPaint.off, onTap: () => Navigator.of(context).pop(false)),
          PaintStrip(label: isNew ? 'Throw away' : 'Undo', paint: StripPaint.red, onTap: () => Navigator.of(context).pop(true)),
        ],
      ),
    );
    if (discard == true) _close();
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
      _update(() {
        _image = picked;
        _resetImageTransform();
      });
    }
  }

  Future<void> _pickImageFromSource(ImageSource source) async {
    _lostPhotoTimer?.cancel();
    try {
      // Android may end the app while the camera or gallery is open.
      _awaitingPhoto = true;
      await _keepDraft();
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 85, maxWidth: 1600);
      if (picked != null) {
        _update(() {
          _image = picked;
          _resetImageTransform();
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open ${source == ImageSource.camera ? 'camera' : 'photo library'}: $e')),
      );
    } finally {
      _awaitingPhoto = false;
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
        builder: (context) => BoardDialog(
          title: title,
          actions: [PaintStrip(label: 'OK', paint: StripPaint.green, onTap: () => Navigator.of(context).pop())],
          content: Text(message),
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

  /// A price as typed, or null while it is not one clear amount. An untouched
  /// field keeps the saved price.
  double? _priceIn(TextEditingController controller, double? saved) {
    if (saved != null && controller.text == saved.toString()) return saved;
    return isUnclearPrice(controller.text) ? null : parseNumberInput(controller.text);
  }

  double? get _pricePerUnit => _priceIn(_pricePerUnitController, widget.initial?.pricePerUnit);
  double? get _totalCost => _priceIn(_totalCostController, widget.initial?.totalCost);

  Future<void> _save() async {
    if (_saving) return;
    final invalid = _invalidNumberFields;
    if (invalid.isNotEmpty) {
      await _showProblem('Check these numbers', '${invalid.join(', ')}: use a plain number like 6.5, or leave it empty.');
      return;
    }
    for (final (label, controller, price) in [
      ('Price per unit', _pricePerUnitController, _pricePerUnit),
      ('Total cost', _totalCostController, _totalCost),
    ]) {
      if (price != null || !isUnclearPrice(controller.text)) continue;
      final typed = controller.text.trim();
      final [whole, part] = typed.split(RegExp('[.,]'));
      await _showProblem('Which price?', '$label: $typed can mean two amounts. Write $whole$part, or $whole.${part.substring(0, 2)}.');
      return;
    }
    _update(() => _saving = true);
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
          pricePerUnit: _pricePerUnit,
          totalCost: _totalCost,
          image: _image,
          drinkHistory: _drinks ?? [_purchaseDate ?? editorClock()],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      _update(() => _saving = false);
      await _showProblem('Could not save this beer', 'Nothing was changed. $error');
      return;
    }
    _close();
  }

  /// Closes the sheet after a wait, with anything opened over it meanwhile.
  /// Does nothing if the sheet was closed in the meantime.
  void _close([bool? result]) {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    Navigator.of(context)
      ..popUntil((other) => other == route)
      ..pop(result);
  }

  /// Pops the sheet with `true` once the beer is deleted.
  Future<void> _confirmDelete() async {
    final beer = widget.initial!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => BoardDialog(
        title: 'Delete beer?',
        danger: true,
        content: Text("Delete ${beer.title}? Its drinks and photo go with it. This can't be undone."),
        actions: [
          PaintStrip(label: 'Cancel', paint: StripPaint.off, onTap: () => Navigator.of(context).pop(false)),
          PaintStrip(label: 'Delete', paint: StripPaint.red, onTap: () => Navigator.of(context).pop(true)),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    _update(() => _saving = true);
    try {
      await widget.repository.deleteBeer(beer.id);
    } catch (error) {
      if (!mounted) return;
      _update(() => _saving = false);
      await _showProblem('Could not delete this beer', '$error');
      return;
    }
    _close(true);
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
    _update(() {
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
    _update(() {
      _purchaseLocationType = PurchaseLocationType.other;
      _purchaseLocationController.text = savedValue;
      _purchaseSelection = purchaseSelectionForSaved(savedValue);
    });
  }

  /// Rebuilds the card and any slip open over it, which is its own route.
  final _revision = ValueNotifier<int>(0);

  void _update(VoidCallback change) {
    if (!mounted) return;
    // Setting a controller's text inside [change] calls back here.
    if (_updating) {
      change();
      return;
    }
    _updating = true;
    setState(change);
    _updating = false;
    _revision.value++;
  }

  void _typed() => _update(() {});

  List<TextEditingController> get _controllers => [
        _titleController,
        _breweryController,
        _styleController,
        _abvController,
        _ibuController,
        _notesController,
        _purchaseLocationController,
        _pricePerUnitController,
        _totalCostController,
      ];

  /// The beer as filled in so far, for the card to show.
  BeerEntry get _preview => BeerEntry(
        id: widget.initial?.id ?? '',
        title: _titleController.text,
        imagePath: '',
        imageScale: _imageScale,
        imageOffsetX: _imageOffsetX,
        imageOffsetY: _imageOffsetY,
        type: _type,
        sweetnessRating: _sweetnessRating,
        bitternessRating: _bitternessRating,
        bodyRating: _bodyRating,
        acidityRating: _acidityRating,
        overallRating: _overallRating,
        brewery: _breweryController.text,
        style: _styleController.text,
        abv: parseNumberInput(_abvController.text),
        ibu: parseNumberInput(_ibuController.text),
        notes: _notesController.text,
        flavorProfiles: _selectedFlavorProfiles,
        purchaseLocationType: _purchaseLocationType,
        purchaseLocation: _usesCustomPurchaseLocation ? _purchaseLocationController.text : '',
        purchaseDate: _purchaseDate,
        productFormat: _productFormat,
        pricePerUnit: _pricePerUnit,
        totalCost: _totalCost,
        favorite: widget.initial?.favorite ?? false,
        drinkHistory: _drinks ?? [_purchaseDate ?? editorClock()],
        createdAt: widget.initial?.createdAt ?? editorClock(),
      );

  void _setScore(BeerScore score, int value) => _update(() => _applyScore(score, value));

  void _applyScore(BeerScore score, int value) {
    switch (score) {
      case BeerScore.sweet:
        _sweetnessRating = value;
      case BeerScore.bitter:
        _bitternessRating = value;
      case BeerScore.body:
        _bodyRating = value;
      case BeerScore.acidity:
        _acidityRating = value;
      case BeerScore.overall:
        _overallRating = value;
    }
  }

  Future<void> _openSlip(String title, int sheet, WidgetBuilder builder) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => _PaperSlip(
          title: title,
          sheet: sheet,
          child: ValueListenableBuilder(valueListenable: _revision, builder: (context, _, __) => builder(context)),
        ),
      );

  /// Opens the slip for one line of the card's front; Next walks to the others.
  Future<void> _openTextSlip(int start) {
    final breweries = <String>{
      for (final beer in widget.repository.entries)
        if (beer.brewery.trim().isNotEmpty) beer.brewery.trim(),
    }.toList();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _TextSlip(
        start: start,
        fields: [
          _SlipField('Beer name', _titleController, hint: 'What does the label say?', maxLength: beerTitleMaxLength),
          _SlipField('ABV', _abvController, hint: 'e.g. 6.5', number: true),
          _SlipField('IBU', _ibuController, hint: 'e.g. 45', number: true),
          _SlipField('Brewery', _breweryController, hint: 'Who made it?', suggestions: breweries),
          _SlipField('Style', _styleController, hint: 'e.g. Hazy IPA'),
        ],
      ),
    );
  }

  Future<void> _openNotesSlip() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => _TextSlip(
          start: 0,
          firstSheet: 2,
          fields: [_SlipField('Notes', _notesController, hint: 'How was it?', maxLength: beerNotesMaxLength, maxLines: 3)],
        ),
      );

  Future<void> _openGuide() => _openSlip(
        'What the scores mean',
        2,
        (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final line in [
              'Sweet: how sweet or caramel-like it tastes.',
              'Bitter: hop bite and dry finish.',
              'Body: how thick, heavy, or full it feels.',
              'Acidity: tart, bright, or tangy edge.',
              'Overall: how much you liked it.',
            ])
              Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Text(line, style: _slipText)),
          ],
        ),
      );

  Widget _buildPurchaseSlip(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            iconEnabledColor: _slipPurple,
            key: ValueKey(_purchaseSelection),
            // ignore: deprecated_member_use
            value: _purchaseSelection,
            style: _slipText,
            decoration: const InputDecoration(labelText: 'Bought at'),
            items: _purchaseSelectionItems(),
            onChanged: _onPurchaseSelectionChanged,
          ),
          if (_purchaseSelection == _customPurchaseSelection) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _purchaseLocationController,
              style: _slipText,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Custom bought at', hintText: 'Store, pub, taproom, or venue name'),
            ),
            if (_canSaveCustomPurchaseLocation) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: _PaperButton(label: 'Save to list', onPressed: _saveCustomPurchaseLocation),
              ),
            ],
          ],
          const SizedBox(height: 12),
          DropdownButtonFormField<ProductFormat>(
            isExpanded: true,
            iconEnabledColor: _slipPurple,
            // ignore: deprecated_member_use
            value: _productFormat,
            style: _slipText,
            decoration: const InputDecoration(labelText: 'Serving size'),
            items: ProductFormat.values
                .map((format) => DropdownMenuItem(value: format, child: Text(format.label)))
                .toList(),
            onChanged: (value) {
              if (value != null) {
                _update(() => _productFormat = value);
              }
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _pricePerUnitController,
                  style: _slipText,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Price per unit', hintText: 'e.g. 2.50'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _totalCostController,
                  style: _slipText,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Total cost', hintText: 'e.g. 12.99'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _PaperButton(key: const ValueKey('purchase-date'), label: _purchaseDate == null ? 'Set purchase date' : formatDay(context, _purchaseDate!), onPressed: _pickPurchaseDate),
          if (_purchaseDate != null) ...[
            const SizedBox(height: 8),
            // The time sits here, not on the button, so narrow phones fit the date.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _pickPurchaseTime,
                  child: Text(
                    hasTimeOfDay(_purchaseDate!) ? 'At ${formatTime(context, _purchaseDate!)}' : 'Add time',
                  ),
                ),
                TextButton(onPressed: () => _update(() => _purchaseDate = null), child: const Text('Clear date')),
              ],
            ),
          ],
        ],
      );

  @override
  Widget build(BuildContext context) {
    final image = _image ?? (widget.initial?.imagePath.isNotEmpty == true ? XFile(widget.initial!.imagePath) : null);
    final isNew = widget.initial == null;
    final touch = defaultTargetPlatform == TargetPlatform.android;
    final tap = touch ? 'Tap' : 'Click';

    return PopScope(
      canPop: _saving || !_changed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askToDiscard();
      },
      child: SafeArea(
        child: Theme(
          data: _editorTheme(Theme.of(context)),
          child: _GrungeSheetFrame(
            // The card keeps one text size, and the rows around it grow only a
            // little. The slips you type on follow the phone's text size.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: AbsorbPointer(
                // Nothing may open over the sheet while it is about to close.
                absorbing: _saving,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 8, 0),
                      child: Row(
                        children: [
                          Expanded(
                            // Shrinks beside the buttons on small phones and with large text.
                            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: PageTitle(isNew ? 'New beer' : 'Edit beer')),
                          ),
                          if (!isNew)
                            TextButton(
                              onPressed: _saving ? null : _confirmDelete,
                              style: TextButton.styleFrom(foregroundColor: const Color(0xFFE08A78)),
                              child: const Text('Delete beer'),
                            ),
                          TextButton(
                            onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
                            style: TextButton.styleFrom(foregroundColor: _paper),
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                    ),
                    _TypeStrip(selected: _type, onSelected: (type) => _update(() => _type = type)),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) => SingleChildScrollView(
                          // Short windows scroll instead of shrinking the card too far to use.
                          child: SizedBox(
                            height: math.max(constraints.maxHeight, 480),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                              child: Center(
                                child: BeerLabelCard(
                                  beer: _preview,
                                  edits: BeerCardEdits(
                                    saving: _saving,
                                    onTitle: () => _openTextSlip(0),
                                    onAbv: () => _openTextSlip(1),
                                    onIbu: () => _openTextSlip(2),
                                    onBrewery: () => _openTextSlip(3),
                                    onStyle: () => _openTextSlip(4),
                                    onNotes: _openNotesSlip,
                                    onFlavors: _openFlavorPicker,
                                    onScore: _setScore,
                                    onPurchase: () => _openSlip('Purchase info', 1, _buildPurchaseSlip),
                                    onDrinks: () => _openSlip('Drinks', 3, _buildDrinksSlip),
                                    onSave: _save,
                                    onSideChanged: (back) => _update(() => _onBack = back),
                                    photo: _ImagePickerTile(
                                      image: image,
                                      colors: BeerCardColors.of(context, _type),
                                      onTap: _pickImage,
                                      imageScale: _imageScale,
                                      imageOffsetX: _imageOffsetX,
                                      imageOffsetY: _imageOffsetY,
                                      onImageTransformChanged: (scale, offsetX, offsetY) => _update(() {
                                        _imageScale = scale;
                                        _imageOffsetX = offsetX;
                                        _imageOffsetY = offsetY;
                                      }),
                                      onResetImageTransform: image == null ? null : () => _update(_resetImageTransform),
                                      onPreview: image == null
                                          ? null
                                          : () => showImagePreview(context, image.path, title: _titleController.text.isEmpty ? 'Beer photo' : _titleController.text),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      // Shrinks to one line on narrow phones.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _onBack
                            ? TextButton(
                                onPressed: _openGuide,
                                style: TextButton.styleFrom(foregroundColor: _paper),
                                child: Text('$tap the mugs to score. What do they mean?', maxLines: 1),
                              )
                            : Text(
                                image == null
                                    ? '$tap anything on the card to fill it in'
                                    : 'Photo: ${touch ? 'drag / pinch to frame' : 'drag / scroll to frame'}',
                                maxLines: 1,
                                style: const TextStyle(fontFamily: _typewriter, fontSize: 14, color: _paper),
                              ),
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

  Future<void> _openFlavorPicker() async {
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // A swipe down must not throw away the picks.
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (context) => FlavorPickerSheet(initial: _selectedFlavorProfiles),
    );
    if (result != null && mounted) {
      _update(() {
        _selectedFlavorProfiles
          ..clear()
          ..addAll(result.take(3));
      });
    }
  }

  // Like the back of the card: the newest five until "Show all".
  static const _drinksShownFolded = 5;

  Widget _buildDrinksSlip(BuildContext context) {
    final following = _drinks == null;
    final drinks = (_drinks ?? [_purchaseDate ?? editorClock()]).reversed.toList();
    final shown = _showAllDrinks ? drinks : drinks.take(_drinksShownFolded).toList();
    final count = drinks.length;
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            count == 0 ? 'No drinks yet' : count == 1 ? '1 drink' : '$count drinks',
            style: _slipText,
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < shown.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Image.asset('assets/back-card/beer-mug-purple-filled.png', width: 18, height: 23, cacheWidth: 100),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      following
                          ? (_purchaseDate == null ? 'Today, when you save' : '${formatDateTime(context, _purchaseDate)} (purchase date)')
                          : formatDateTime(context, shown[i]),
                      style: _slipText,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: _slipPurple),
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
                onPressed: () => _update(() => _showAllDrinks = !_showAllDrinks),
                child: Text(_showAllDrinks ? 'Show fewer' : 'Show all $count'),
              ),
            ),
          const SizedBox(height: 8),
          _PaperButton(label: 'Add a past drink', onPressed: _addPastDrink),
        ],
    );
  }

  /// The drinks to edit; on a new beer this fixes its first drink to the date
  /// it currently shows.
  List<DateTime> _editableDrinks() => _drinks ??= [_purchaseDate ?? editorClock()];

  // By position: drinks added with just a day can share a time.
  void _removeDrink({required int newestFirstIndex}) {
    _update(() {
      final drinks = _editableDrinks();
      drinks.removeAt(drinks.length - 1 - newestFirstIndex);
    });
  }

  Future<TimeOfDay?> _askTime(String helpText, DateTime initial) => showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(initial),
        helpText: helpText,
        cancelText: 'Skip',
        // Flutter's typed-time view runs out of room with larger text.
        builder: (context, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
      );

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
    final time = await _askTime('Drink time (optional)', now);
    if (!mounted) {
      return;
    }
    final when = time == null ? day : DateTime(day.year, day.month, day.day, time.hour, time.minute);
    if (when.isAfter(now)) {
      await _showProblem('That time is still to come', 'Pick a time that has passed, or Skip to log just the day.');
      return;
    }
    _update(() => _editableDrinks()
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
    _update(() => _purchaseDate = withOldTime.isAfter(now) ? day : withOldTime);
    await _pickPurchaseTime();
  }

  Future<void> _pickPurchaseTime() async {
    final current = _purchaseDate;
    if (current == null) {
      return;
    }
    final now = editorClock();
    final time = await _askTime('Purchase time (optional)', hasTimeOfDay(current) ? current : now);
    if (time == null || !mounted) {
      return;
    }
    final picked = DateTime(current.year, current.month, current.day, time.hour, time.minute);
    if (picked.isAfter(now)) {
      await _showProblem('That time is still to come', 'Pick a time that has passed, or Skip to keep just the day.');
      return;
    }
    _update(() => _purchaseDate = picked);
  }
}

const String _typewriter = 'Special Elite';

/// Off-white body text on the dark boards.
const Color _paper = Color(0xFFEDEDE6);

/// Secondary text and idle outlines.
const Color _muted = Color(0xFFA9A9A2);
const Color _edge = Color(0xFF4A4A46);

/// Dark ink on the paper slips, as on the back of the card.
const Color _slipInk = Color(0xFF1E120A);
const Color _slipPurple = Color(0xFF6B2E86);
const TextStyle _slipText = TextStyle(fontFamily: _typewriter, fontSize: 16, color: _slipInk);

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

/// The workbench: dark planks with hops sprayed on them behind the card's
/// corners, and a neon top edge.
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
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xFF1C1B1A),
            image: DecorationImage(image: AssetImage('assets/editor/bench.webp'), fit: BoxFit.cover, filterQuality: FilterQuality.medium),
          ),
          child: Stack(
            children: [
              const Positioned(right: -22, top: 112, child: _SprayedHops('purple', angle: 0.2)),
              const Positioned(left: -30, bottom: 46, child: _SprayedHops('green', angle: -0.2)),
              // Transparent Material so ink, ListTiles and ExpansionTiles paint
              // above the planks instead of behind them.
              Positioned.fill(child: Material(type: MaterialType.transparency, child: child)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SprayedHops extends StatelessWidget {
  const _SprayedHops(this.color, {required this.angle});

  final String color;
  final double angle;

  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: angle,
        child: Image.asset(
          'assets/editor/hops-$color.webp',
          width: 150,
          opacity: const AlwaysStoppedAnimation(0.6),
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
        ),
      );
}

/// The beer types as painted strips in the colours their cards take.
class _TypeStrip extends StatefulWidget {
  const _TypeStrip({required this.selected, required this.onSelected});

  final BeerType selected;
  final ValueChanged<BeerType> onSelected;

  @override
  State<_TypeStrip> createState() => _TypeStripState();
}

class _TypeStripState extends State<_TypeStrip> {
  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showSelected(Duration.zero));
  }

  @override
  void didUpdateWidget(_TypeStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _showSelected(still ? Duration.zero : const Duration(milliseconds: 250)));
    }
  }

  void _showSelected(Duration duration) {
    final target = _selectedKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target, alignment: 0.5, duration: duration, curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Row(
        children: [
          for (final type in BeerType.values.where((type) => type != BeerType.all))
            _strip(context, type, selected: type == widget.selected),
        ],
      ),
    );
  }

  Widget _strip(BuildContext context, BeerType type, {required bool selected}) {
    final colors = BeerCardColors.of(context, type);
    return Semantics(
      key: selected ? _selectedKey : null,
      button: true,
      selected: selected,
      child: InkWell(
        key: ValueKey('type-${type.name}'),
        onTap: () => widget.onSelected(type),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: AnimatedScale(
            scale: selected ? 1.08 : 0.92,
            duration: const Duration(milliseconds: 150),
            child: Container(
              width: 92,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: const ResizeImage(AssetImage('assets/cards/sour/style-banner.png'), width: 400),
                  fit: BoxFit.fill,
                  colorFilter: colors.bannerFilter,
                  opacity: selected ? 1 : 0.55,
                ),
              ),
              child: Text(
                type.label,
                maxLines: 1,
                style: TextStyle(fontFamily: _typewriter, fontSize: 16, color: selected ? colors.title : _paper),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A slip of paper that slides up over the card to write on.
class _PaperSlip extends StatelessWidget {
  /// Width over height of slip-paper.png.
  static const _paperShape = 800 / 1211;

  const _PaperSlip({required this.title, required this.sheet, required this.child, this.actions});

  final String title;

  /// Which way the paper lies, so each section seems to get its own sheet.
  final int sheet;
  final Widget child;

  /// Defaults to one Done button.
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(6, media.viewPadding.top + 24, 6, media.viewInsets.bottom),
      child: LayoutBuilder(
        // The sheet of paper slides up from the bottom edge (or the keyboard) at
        // its own proportions: a short slip shows less of it, and one that
        // needs more room than the paper has scrolls. Stretching it to fit
        // squashed the stains.
        builder: (context, constraints) => ConstrainedBox(
          constraints: BoxConstraints(maxHeight: constraints.maxWidth / _paperShape),
          child: Theme(
            data: _slipTheme(Theme.of(context)),
            child: Stack(
              children: [
                Positioned.fill(child: _SlipPaper(sheet)),
                Material(
                  type: MaterialType.transparency,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(34, 30, 34, 14 + (media.viewInsets.bottom > 0 ? 0 : media.viewPadding.bottom)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(title.toUpperCase(), semanticsLabel: title, style: const TextStyle(fontFamily: _typewriter, fontSize: 16, letterSpacing: 1, color: _slipInk)),
                        const SizedBox(height: 8),
                        child,
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: actions ?? [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done'))],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The one paper picture laid four ways: as it is, upside down, mirrored, and
/// both. Its torn edge and stains then differ from slip to slip.
class _SlipPaper extends StatelessWidget {
  const _SlipPaper(this.sheet);

  final int sheet;

  @override
  Widget build(BuildContext context) {
    final upsideDown = sheet.isOdd;
    final mirrored = sheet % 4 >= 2;
    return Transform.flip(
      flipX: mirrored != upsideDown,
      flipY: upsideDown,
      child: DecoratedBox(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: const AssetImage('assets/editor/slip-paper.png'),
            fit: BoxFit.fitWidth,
            // Whichever torn edge ends up on top stays in view.
            alignment: upsideDown ? Alignment.bottomCenter : Alignment.topCenter,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}

/// An ink-stamped button on a paper slip.
class _PaperButton extends StatelessWidget {
  const _PaperButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: _slipPurple,
        side: const BorderSide(color: _slipPurple, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: const TextStyle(fontFamily: _typewriter, fontSize: 17),
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

class _SlipField {
  const _SlipField(this.label, this.controller, {required this.hint, this.maxLength, this.maxLines = 1, this.number = false, this.suggestions = const []});

  final String label;
  final TextEditingController controller;
  final String hint;
  final int? maxLength;
  final int maxLines;
  final bool number;
  final List<String> suggestions;
}

/// A slip with one line to type at a time, and Next to go on to the following one.
class _TextSlip extends StatefulWidget {
  const _TextSlip({required this.fields, required this.start, this.firstSheet = 0});

  final List<_SlipField> fields;
  final int start;

  /// The first line's sheet; every Next takes another.
  final int firstSheet;

  @override
  State<_TextSlip> createState() => _TextSlipState();
}

class _TextSlipState extends State<_TextSlip> {
  late int _index = widget.start;
  late final List<FocusNode> _focus = [for (final _ in widget.fields) FocusNode()];

  bool get _isLast => _index == widget.fields.length - 1;

  @override
  void dispose() {
    for (final node in _focus) {
      node.dispose();
    }
    super.dispose();
  }

  void _next() {
    if (_isLast) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _index++);
    // Straight to the next line, so the keyboard stays up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus[_index].requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final field = widget.fields[_index];
    return _PaperSlip(
      title: field.label,
      sheet: widget.firstSheet + _index,
      actions: [
        if (!_isLast) TextButton(onPressed: _next, child: const Text('Next')),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done')),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: ValueKey(field.label),
            controller: field.controller,
            focusNode: _focus[_index],
            autofocus: true,
            maxLength: field.maxLength,
            minLines: 1,
            maxLines: field.maxLines,
            keyboardType: field.number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
            textCapitalization: field.maxLines > 1 ? TextCapitalization.sentences : TextCapitalization.words,
            textInputAction: _isLast ? TextInputAction.done : TextInputAction.next,
            onEditingComplete: _next,
            style: const TextStyle(fontFamily: _typewriter, fontSize: 24, color: _slipInk),
            decoration: InputDecoration(hintText: field.hint),
          ),
          if (field.suggestions.isNotEmpty)
            ValueListenableBuilder(
              valueListenable: field.controller,
              builder: (context, value, _) {
                final typed = value.text.trim().toLowerCase();
                final matches = field.suggestions.where((item) => item.toLowerCase() != typed && item.toLowerCase().contains(typed)).take(3);
                return Wrap(
                  spacing: 4,
                  children: [
                    for (final match in matches)
                      TextButton(
                        onPressed: () => field.controller.value = TextEditingValue(text: match, selection: TextSelection.collapsed(offset: match.length)),
                        child: Text(match),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

/// Dark ink on paper for everything inside a slip.
ThemeData _slipTheme(ThemeData base) {
  InputBorder line(double width) => UnderlineInputBorder(borderSide: BorderSide(color: _slipPurple, width: width));
  const faded = Color(0xB31E120A);
  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(primary: _slipPurple, onSurface: _slipInk, onSurfaceVariant: faded),
    canvasColor: const Color(0xFFE9DECC),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: _slipPurple,
      selectionColor: _slipPurple.withValues(alpha: 0.25),
      selectionHandleColor: _slipPurple,
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: false,
      contentPadding: const EdgeInsets.symmetric(vertical: 8),
      labelStyle: const TextStyle(fontFamily: _typewriter, color: faded),
      floatingLabelStyle: const TextStyle(fontFamily: _typewriter, color: _slipPurple),
      hintStyle: TextStyle(fontFamily: _typewriter, color: _slipInk.withValues(alpha: 0.45)),
      counterStyle: const TextStyle(fontFamily: _typewriter, fontSize: 12, color: faded),
      border: line(1.4),
      enabledBorder: line(1.4),
      focusedBorder: line(2.4),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: _slipPurple,
        textStyle: const TextStyle(fontFamily: _typewriter, fontSize: 17),
      ),
    ),
  );
}

class _ImagePickerTile extends StatelessWidget {
  const _ImagePickerTile({
    required this.image,
    required this.colors,
    required this.onTap,
    required this.imageScale,
    required this.imageOffsetX,
    required this.imageOffsetY,
    required this.onImageTransformChanged,
    this.onResetImageTransform,
    this.onPreview,
  });

  final XFile? image;
  final BeerCardColors colors;
  final VoidCallback onTap;
  final double imageScale;
  final double imageOffsetX;
  final double imageOffsetY;
  final void Function(double scale, double offsetX, double offsetY) onImageTransformChanged;
  final VoidCallback? onResetImageTransform;
  final VoidCallback? onPreview;

  @override
  Widget build(BuildContext context) {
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
      final camera = Image.asset('assets/ui/icon-camera-green.png', width: 58, height: 58, cacheWidth: 200);
      return Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const Padding(
                padding: EdgeInsets.all(photoFrameInset - 2),
                child: ColoredBox(color: Color(0xFF0E0E0E)),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (colors.paintFilter case final filter?) ColorFiltered(colorFilter: filter, child: camera) else camera,
                  const SizedBox(height: 10),
                  Text('Add photo', style: TextStyle(fontFamily: _typewriter, fontSize: 18, color: colors.value)),
                  const SizedBox(height: 4),
                  Text(
                    defaultTargetPlatform == TargetPlatform.android ? 'Tap to capture' : 'Click to choose',
                    style: const TextStyle(fontFamily: _typewriter, fontSize: 13, color: _muted),
                  ),
                ],
              ),
              const IgnorePointer(child: Image(image: AssetImage(photoFrameAsset), fit: BoxFit.fill)),
            ],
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
        child: FramedPhoto(
          image: _provider,
          scale: _scale,
          alignX: _alignment.dx,
          alignY: _alignment.dy,
          errorBuilder: (context, error, stackTrace) => Image.asset('assets/cards/shared/default-photo-v1.png', fit: BoxFit.cover, cacheWidth: 400),
        ),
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
