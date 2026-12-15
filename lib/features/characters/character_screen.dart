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

  /// Who the screen opens on. The player by default: he is the one the colours
  /// and the name field belong to, so the figure on screen is the figure those
  /// controls change.
  final CharacterId initial;

  /// Beat picker and the row of everyone on one floor. A player choosing a
  /// character sees the six, the host, his own body and one preview; the pose
  /// list is for whoever is working on the cast. Off in release builds, and off
  /// for the player-facing picker even in debug.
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

  /// The player's shirt colour, kept while he looks at other characters so a
  /// look around does not lose his body.
  late CharacterId _body = widget.initial.isPlayerBody
      ? widget.initial
      : CharacterId.defaultPlayerBody;
  PlayerCharacter? _named;

  late final SeatStore _store = widget.seatStore ?? FileSeatStore();

  @override
  void dispose() {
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

  /// Writes the seat's choice. The host is not a contestant, so looking at him
  /// does not change the seat.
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
    unawaited(_saveSeat());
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

  /// Decode before the first beat paints: the web build measured ~61 ms for a
  /// real atlas, which is a visible hitch on a phone.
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
        // Typing a name puts the player on screen: he is the one being named.
        _selected = _body;
      }
    });
    unawaited(_saveSeat());
  }

  void _onBodyChosen(CharacterId body) {
    setState(() {
      _body = body;
      _selected = body;
      _named = PlayerCharacter.tryNamed(_nameController.text, body: body);
    });
    unawaited(_saveSeat());
  }

  @override
  Widget build(BuildContext context) {
    return ScreenFrame.contentOnly(
      scrollable: true,
      padding: false,
      content: Padding(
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
                style: AppTypography.textTheme.labelSmall,
              ),
            const SizedBox(height: AppSpacing.lg),
            // The figure stands on a stage that is there from the first frame.
            // It used to be a 300 px box holding a spinner until the atlases
            // decoded: a box of nothing on a screen he opens every game, and one
            // that never settles, so nothing could measure the screen either. The
            // slot holds its size and the sprite paints into it when it arrives.
            Center(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: CharacterSprite(id: _selected, beat: _beat, height: 300),
              ),
            ),
            // The name goes under the figure: the host is looking at him and using
            // it, so it belongs to the body on screen, not to a form field. Only
            // once there is a name to show - before that the field's own prompt is
            // the only prompt the screen needs. The space stays reserved either
            // way, so the name appearing does not slide the screen.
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
                // «أنت» leads the list: it is the choice a player makes first, and
                // without it the colour row below would be the only way back to
                // his own body.
                ChoiceChip(
                  label: const Text('أنت'),
                  selected: _selected.isPlayerBody,
                  onSelected: (_) => _select(_body),
                ),
                for (final CharacterId id in CharacterId.cast)
                  ChoiceChip(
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
                label: Text(CharacterId.host.label),
                selected: _selected == CharacterId.host,
                onSelected: (_) => _select(CharacterId.host),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('أنت', style: AppTypography.textTheme.titleMedium),
            Text('اكتب اسمك واختار لون القميص', style: AppTypography.textTheme.labelSmall),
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
                      label: Text(body.label),
                      selected: body == _body,
                      onSelected: (_) => _onBodyChosen(body),
                    ),
                ],
              ),
            ),
            if (_named != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  'المذيع هينادي عليك: ${_named!.displayName}',
                  style: AppTypography.textTheme.bodySmall,
                ),
              ),
            if (widget.devTools) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              Text('الصف كله على أرضية واحدة', style: AppTypography.textTheme.titleMedium),
              Text(
                'بالحجم اللي اللعبة بترسم بيه · ${CharacterScreen.gameHeight.toInt()} بكسل',
                style: AppTypography.textTheme.labelSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              // Two rows, not one: the row scrolls horizontally, so a single row
              // of nine would hide the player off the left edge and the check
              // that matters most — his feet on the cast's floor line — would be
              // the one nobody could see.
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
  }
}
