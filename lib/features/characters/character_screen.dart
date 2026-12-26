import 'dart:async';

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/ornament.dart';
import 'package:family_quiz/core/widgets/screen_frame.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/player_character.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/characters/widgets/character_sprite.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

/// The character screen: pick a person, pick a beat, see the cell that will be
/// drawn in the game.
///
/// It exists for two reasons. It is the one place that proves the atlas mapping
/// (the beat name sits under each pose, so a wrong cell is visible rather than
/// argued about), and it is where the final art lands without touching a line of
/// code: drop the new WebP over `assets/characters/<wire>.webp` and this screen
/// follows.
class CharacterScreen extends StatefulWidget {
  const CharacterScreen({
    super.key,
    this.initial = CharacterId.defaultPlayerBody,
    this.devTools = kDebugMode,
    this.seat = 0,
    this.seatStore,
  });

  final CharacterId initial;

  /// Beat picker and the row of everyone on one floor. A player choosing a
  final bool devTools;

  /// Which seat's choice this screen reads and writes.
  final int seat;

  /// Where the choice is kept. Null means the app's own store, a JSON file in
  /// the support directory; tests pass one in memory.
  final SeatStore? seatStore;

  /// The size the game draws a character at, so this screen shows what a player
  /// actually sees rather than a 384 px cell nobody will look at.
  static const double gameHeight = 112;

  @override
  State<CharacterScreen> createState() => _CharacterScreenState();
}

class _CharacterScreenState extends State<CharacterScreen> {
  late CharacterId _selected = widget.initial;
  CharacterBeat _beat = CharacterBeat.waiting;
  String? _error;
  final TextEditingController _nameController = TextEditingController();

  /// The pending save, while the player is still typing.
  Timer? _saveDebounce;

  late CharacterId _body = widget.initial.isPlayerBody
      ? widget.initial
      : CharacterId.defaultPlayerBody;
  PlayerCharacter? _named;

  late final SeatStore _store = widget.seatStore ?? FileSeatStore();

  @override
  void dispose() {
    // A choice made and then left before the debounce fired is still a choice:
    // flush it instead of dropping the last keystroke.
    if (_saveDebounce?.isActive ?? false) {
      _saveDebounce!.cancel();
      unawaited(_saveSeat());
    }
    _nameController.dispose();
    super.dispose();
  }

  /// Puts back the seat's stored choice. A seat that has never been written
  /// leaves the screen on its defaults; a stored value that cannot be read is
  /// shown as an error rather than quietly replaced.
  Future<void> _restoreSeat() async {
    try {
      final SeatCharacter? stored = await _store.read(widget.seat);
      if (!mounted || stored == null) {
        return;
      }
      setState(() {
        _selected = stored.id;
        if (stored.id.isPlayerBody) {
          _body = stored.id;
          _named = PlayerCharacter.tryNamed(stored.name ?? '', body: stored.id);
          _nameController.text = _named?.displayName ?? '';
        }
      });
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    }
  }

  /// One write per burst of typing, not one per character.
  ///
  /// The name field saves as it is typed, and the store rewrites the whole seats
  /// file on every write. A write per keystroke is a file rewrite per letter on
  /// the oldest phone in the family, for a value that is only interesting once
  /// the typing stops. The timer is restarted on each change and the value it
  /// writes is whatever the seat holds when it fires.
  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 250), () {
      _saveDebounce = null;
      unawaited(_saveSeat());
    });
  }

  Future<void> _saveSeat() async {
    final CharacterId chosen = _selected;
    if (!chosen.isPlayer && chosen.role == CharacterRole.host) {
      return;
    }
    try {
      await _store.write(
        widget.seat,
        SeatCharacter(id: chosen, name: chosen.isPlayerBody ? _named?.name : null),
      );
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    }
  }

  void _select(CharacterId id) {
    setState(() => _selected = id);
    _scheduleSave();
  }

  @override
  void initState() {
    super.initState();
    unawaited(_restoreSeat());
    // Warm cache (a second visit, or a test that preloaded): draw immediately.
    // The atlases are decoded in the background and the sprites paint when they
    // arrive; the screen lays itself out either way, so there is nothing to wait
    // for before the first frame.
    unawaited(_preload());
  }

  Future<void> _preload() async {
    try {
      await CharacterAtlasCache.instance.preload(CharacterId.values);
      if (!mounted) {
        return;
      }
      setState(() {});
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.toString();
      });
    }
  }

  String _beatName(CharacterBeat beat) {
    return _selected.isPlayer ? beat.label : kHostBeatLabel[beat]!;
  }

  void _onNameChanged(String value) {
    setState(() {
      _named = PlayerCharacter.tryNamed(value, body: _body);
      if (_named != null) {
        _selected = _body;
      }
    });
    _scheduleSave();
  }

  void _onBodyChosen(CharacterId body) {
    setState(() {
      _body = body;
      _selected = body;
      _named = PlayerCharacter.tryNamed(_nameController.text, body: body);
    });
    _scheduleSave();
  }

  @override
  Widget build(BuildContext context) {
    return ScreenFrame.contentOnly(
      scrollable: true,
      padding: false,
      content: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // The figure is the point of this screen, and it was a fixed 300 px
          // whatever the phone: on a 320x568 screen the card took 340 of 568 -
          // 60% of the phone - and the chips below paid for it, the last row
          // cut off the bottom. It keeps its size on a tall phone and gives
          // height back on a short one.
          // The screen scrolls, so the column's own height constraint is
          // infinite; the phone's height is the number this needs.
          final double viewport = MediaQuery.sizeOf(context).height;
          final double figure = (viewport * 0.33).clamp(150.0, 300.0);
          return ChipTheme(
            // The chip's own box was 48 and the ink inside it 39, so the thing
            // a finger actually hits was under the floor on every chip on this
            // screen. Nine px of vertical padding on the chip takes the ink to
            // 46 without changing the row's look.
            data: ChipTheme.of(context).copyWith(
              // 11 px of vertical padding, with shrinkWrap on each chip below,
              // so the chip's box IS its ink: 45 px. With the default tap
              // padding the box was 48 and the ink 39, and growing the padding
              // inside a 48 px box is capped.
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            ),
            child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // A screen heading, not a selection label: it never repeats what the
            // caption under the figure already says.
            Text('اختار شخصيتك', style: AppTypography.textTheme.headlineMedium),
            // The wire name and the cell are for whoever works on the cast; a
            // player gets the name alone, not a second copy of it.
            if (widget.devTools)
              Text(
                '${_selected.wire} · ${_beatName(_beat)}',
                style: AppTypeSnap.of(AppTypography.textTheme.labelSmall),
              ),
            const SizedBox(height: AppSpacing.lg),
            Center(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: CharacterSprite(id: _selected, beat: _beat, height: figure),
              ),
            ),
            Visibility(
              visible: _named != null && _selected.isPlayerBody,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  _named?.displayName ?? '',
                  textAlign: TextAlign.center,
                  style: AppTypography.textTheme.titleMedium,
                ),
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text(_error!, style: AppTypography.textTheme.bodySmall),
            ],
            if (widget.devTools) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              const OrnamentDivider(),
              const SizedBox(height: AppSpacing.lg),
              Text('الحركة', style: AppTypography.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  // Cell order, not enum order: a numbered list that is not in
                  // number order misleads whoever reads it next.
                  for (final CharacterBeat beat
                      in CharacterBeat.values.toList()..sort(
                        (CharacterBeat a, CharacterBeat b) => cellOf(a).compareTo(cellOf(b)),
                      ))
                    ChoiceChip(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      label: Text('${_beatName(beat)} · ${cellOf(beat)}'),
                      selected: beat == _beat,
                      onSelected: (_) => setState(() => _beat = beat),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text('اللاعبين', style: AppTypography.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                ChoiceChip(
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  label: const Text('أنت'),
                  selected: _selected.isPlayerBody,
                  onSelected: (_) => _select(_body),
                ),
                for (final CharacterId id in CharacterId.cast)
                  ChoiceChip(
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    label: Text(id.hasAtlas ? id.label : '${id.label} (ناقص)'),
                    selected: id == _selected,
                    onSelected: (_) => _select(id),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('المذيع', style: AppTypography.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ChoiceChip(
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(CharacterId.host.label),
                selected: _selected == CharacterId.host,
                onSelected: (_) => _select(CharacterId.host),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('أنت', style: AppTypography.textTheme.titleMedium),
            Text('اكتب اسمك واختار لون القميص', style: AppTypeSnap.of(AppTypography.textTheme.labelSmall)),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _nameController,
              onChanged: _onNameChanged,
              maxLength: PlayerCharacter.maxNameLength,
              style: AppTypography.textTheme.bodyMedium?.copyWith(color: AppColors.cream),
              decoration: const InputDecoration(
                hintText: 'اكتب اسمك',
                counterText: '',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            // The colours belong to «أنت»: a family member has no colour to pick,
            // and a control that cannot change what is on screen reads as broken.
            // The space is kept while it is hidden so picking a family member does
            // not make the whole screen jump.
            Visibility(
              visible: _selected.isPlayerBody,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  for (final CharacterId body in CharacterId.playerBodies)
                    ChoiceChip(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      label: Text(body.label),
                      selected: body == _body,
                      onSelected: (_) => _onBodyChosen(body),
                    ),
                ],
              ),
            ),
            // The line that stood here said «المذيع هينادي عليك: <name>». No host
            // says it: the quiz has no host voice, `PlayerNames` is a hook with
            // no caller, and the Millionaire host uses the name typed on its own
            // start screen. A caption that promises what the code does not do is
            // worse than no caption, so the promise is gone rather than made
            // true - wiring a host to say it is a feature, not a fix.
            if (widget.devTools) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              Text('الصف كله على أرضية واحدة', style: AppTypography.textTheme.titleMedium),
              Text(
                'بالحجم اللي اللعبة بترسم بيه · ${CharacterScreen.gameHeight.toInt()} بكسل',
                style: AppTypeSnap.of(AppTypography.textTheme.labelSmall),
              ),
              const SizedBox(height: AppSpacing.sm),
              CharacterRow(ids: CharacterId.cast, beat: _beat, height: CharacterScreen.gameHeight),
              const SizedBox(height: AppSpacing.sm),
              CharacterRow(
                ids: CharacterId.playerBodies,
                beat: _beat,
                height: CharacterScreen.gameHeight,
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
            ),
          );
        },
      ),
    );
  }
}
