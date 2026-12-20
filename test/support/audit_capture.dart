/// The audit instrument: render a real screen at a real size, write the picture
/// and walk the render tree for the facts a picture cannot be argued with.
///
/// This is not a test suite. Nothing here asserts, because an audit that fails
/// on a bad layout stops measuring the rest of them; the facts go into
/// `build/audit/before/index.json` and the document reads them. It is tagged
/// `audit` and skipped in the default run (`dart_test.yaml`), and its PNGs live
/// under `build/`, which is git-ignored: they are evidence for the gallery, not
/// fixtures a golden may depend on.
///
/// Two rules the previous lane paid for and this file keeps:
///  * the tree is torn down between captures (`pumpWidget(SizedBox)` in the
///    caller), because pumping the same widget type twice keeps its State and a
///    Scrollable then carries one size's offset into the next capture;
///  * `pumpAndSettle` is never used, because a host that breathes schedules a
///    frame for ever. Fixed pumps only.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:flutter/foundation.dart' show FlutterExceptionHandler;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_harness.dart' show settleImages;



/// Where the BEFORE set is written. Under `build/`, so it is never committed
/// and never mistaken for a golden baseline.
const String kAuditOutDir = 'build/audit/before';

/// One viewport the audit renders at. Logical pixels; the capture is taken at
/// 1:1 so the PNG's pixel size is the size a person sees.
@immutable
class AuditSize {
  const AuditSize(this.label, this.width, this.height);

  final String label;
  final double width;
  final double height;

  Size get size => Size(width, height);
}

/// Nine sizes, smallest phone to tablet in both orientations.
///
/// 320x568 is the floor the app has to survive; 412x915 is the size the design
/// is drawn against; the two tablet entries are the family tablet he actually
/// plays on, held landscape as well as portrait because a board is the one
/// screen a family turns sideways.
const List<AuditSize> kAuditSizes = <AuditSize>[
  AuditSize('320x568', 320, 568),
  AuditSize('360x640', 360, 640),
  AuditSize('360x800', 360, 800),
  AuditSize('390x844', 390, 844),
  AuditSize('412x915', 412, 915),
  AuditSize('430x932', 430, 932),
  AuditSize('600x960', 600, 960),
  AuditSize('960x600', 960, 600),
  AuditSize('1280x800', 1280, 800),
];

/// The app's own chrome, built exactly as `FamilyQuizApp` builds it: one theme,
/// Arabic locale, RTL forced at the root, and the same text-scale clamp. The
/// clamp matters: the real app cannot reach 200% (it stops at 160%), so an
/// audit that measured 200% without it would report a layout the player never
/// sees.
Widget auditFrame(Widget child, {required AppState state, ModeAccent accent = ModeAccent.brass}) {
  return AppScope(
    state: state,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      locale: const Locale('ar', 'EG'),
      supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (BuildContext context, Widget? inner) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: 0.9,
            maxScaleFactor: 1.6,
            child: inner ?? const SizedBox.shrink(),
          ),
        );
      },
      home: Scaffold(
        backgroundColor: AppColors.ink,
        body: WarmBackground(accent: accent, child: SafeArea(child: child)),
      ),
    ),
  );
}

/// One measured tap target: the smallest thing a finger has to hit.
class AuditTapTarget {
  AuditTapTarget({
    required this.width,
    required this.height,
    required this.left,
    required this.top,
    required this.kind,
  });

  final double width;
  final double height;
  final double left;
  final double top;
  final String kind;

  /// Under the floor, with an epsilon: a 44 px target measured through
  /// rounding comes back as 43.9999 and a 44 px boundary is not a violation.
  /// Half a pixel is smaller than any real miss and larger than any rounding.
  static const double _epsilon = 0.5;

  static const double _floor = 44;

  bool get under44 => width < _floor - _epsilon || height < _floor - _epsilon;

  Map<String, Object?> toJson() => <String, Object?>{
    'w': _r(width),
    'h': _r(height),
    'x': _r(left),
    'y': _r(top),
    'kind': kind,
  };
}

/// One frame of the audit: a screen at a size, its picture, and its facts.
class AuditFrame {
  AuditFrame({
    required this.id,
    required this.title,
    required this.size,
    required this.textScale,
    required this.png,
    required this.textSizes,
    required this.textColours,
    required this.radii,
    required this.textCount,
    required this.clipped,
    required this.tapTargets,
    required this.overlaps,
    required this.verticalGaps,
    required this.imageShare,
    required this.failures,
    required this.edgeInk,
    required this.inkColours,
    this.note,
  });

  final String id;
  final String title;
  final AuditSize size;
  final double textScale;
  final String png;
  final List<double> textSizes;
  final List<String> textColours;
  final List<double> radii;
  final int textCount;

  /// Text whose box leaves the viewport. `inScrollable` says whether the text
  /// sits inside a scroll view, where being past the edge is content below the
  /// fold rather than a cut.
  final List<Map<String, Object?>> clipped;
  final List<AuditTapTarget> tapTargets;

  /// Pairs of tap targets whose rectangles intersect. Two things a finger can
  /// hit in the same place is a defect the picture alone does not name.
  final List<Map<String, Object?>> overlaps;

  /// Runs of rows with no content box in them, in logical pixels. Measured from
  /// the render tree rather than from the pixels: a background gradient makes
  /// "empty" a judgement call on a picture, and a box is a fact.
  final List<Map<String, Object?>> verticalGaps;

  /// The largest run of empty rows anywhere in the column, with where it sits.
  /// `verticalGaps` already lists every run; this names the worst one, because
  /// a layout can be balanced above and below the thing it centres and still
  /// have a hole somewhere else in the column.
  Map<String, Object?>? get largestBand {
    Map<String, Object?>? worst;
    for (final Map<String, Object?> gap in verticalGaps) {
      if (worst == null || (gap['height']! as double) > (worst['height']! as double)) {
        worst = gap;
      }
    }
    return worst;
  }
  final double imageShare;
  final List<String> failures;

  /// Bright pixels touching each boundary of the picture. A cut title leaves
  /// ink in row 0; a card half off the side leaves ink in column 0.
  final Map<String, int> edgeInk;

  /// Distinct colours in the picture, sampled across it. One or two means the
  /// surface painted nothing: the same failure the screenshot harnesses had,
  /// where an empty box laid out perfectly and every run was green.
  final int inkColours;
  final String? note;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'size': size.label,
    'width': size.width,
    'height': size.height,
    'textScale': textScale,
    'png': png,
    'textSizes': textSizes,
    'textColours': textColours,
    'radii': radii,
    'textCount': textCount,
    'clipped': clipped,
    'tapTargetCount': tapTargets.length,
    'tapTargetsUnder44': tapTargets.where((AuditTapTarget t) => t.under44).length,
    'smallestTapTargets': (List<AuditTapTarget>.of(tapTargets)
          ..sort((AuditTapTarget a, AuditTapTarget b) => (a.width * a.height).compareTo(b.width * b.height)))
        .take(8)
        .map((AuditTapTarget t) => t.toJson())
        .toList(),
    'overlaps': overlaps,
    'verticalGaps': verticalGaps,
    'largestBand': largestBand,
    'imageShare': _r(imageShare),
    'failures': failures,
    'edgeInk': edgeInk,
    'inkColours': inkColours,
    if (note != null) 'note': note,
  };
}

/// Every frame captured in this run, in capture order. Written to
/// `build/audit/before/index.json` after each capture, so a run that dies
/// half-way still leaves a usable index for what it did capture.
final List<AuditFrame> auditIndex = <AuditFrame>[];

double _r(double value) => double.parse(value.toStringAsFixed(2));

String _hex(Color colour) {
  final int value = colour.toARGB32();
  return '#${value.toRadixString(16).padLeft(8, '0').toUpperCase()}';
}

Rect _rectOf(RenderObject object) {
  final RenderBox box = object as RenderBox;
  // The size has to come through the transform too. A text scaled down by a
  // FittedBox is painted at the scale, but its layout size is the size it would
  // have had unscaled - so position alone said the topic word ran 24 px off the
  // screen when the ink was comfortably inside the plate.
  return MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
}

/// [auditRectOf] and [auditClippedBy] are the two halves of the clip rule, and
/// they are public so a test can hold them both ways: a scaled text that fits
/// must not read as clipped, and a text in a box narrower than its ink must.
@visibleForTesting
Rect auditRectOf(RenderObject object) => _rectOf(object);

@visibleForTesting
Rect? auditClippedBy(Element element, Rect rect) => _clippedBy(element, rect);

/// The box that actually cuts the text off, if any ancestor clips it.
///
/// The screen edge is one way to lose a word; a fixed box that is smaller than
/// its content is the other, and it is the one the audit calls `scroll: null`.
/// Both are defects; only the first used to be detected.
Rect? _clippedBy(Element element, Rect rect) {
  Rect? cutter;
  element.visitAncestorElements((Element ancestor) {
    final RenderObject? object = ancestor.renderObject;
    if (object is RenderClipRect || object is RenderClipRRect || object is RenderClipPath) {
      if (object is RenderBox && object.hasSize) {
        final Rect clip = MatrixUtils.transformRect(
          object.getTransformTo(null),
          Offset.zero & object.size,
        );
        if (!clip.inflate(0.5).contains(rect.topLeft) || !clip.inflate(0.5).contains(rect.bottomRight)) {
          cutter = clip;
          return false;
        }
      }
    }
    return true;
  });
  return cutter;
}

/// One private-use character and nothing else: a Material icon's glyph.
bool _isIconGlyph(String text) {
  if (text.isEmpty) {
    return false;
  }
  for (final int rune in text.runes) {
    final bool privateUse = (rune >= 0xE000 && rune <= 0xF8FF) || rune >= 0xF0000;
    if (!privateUse) {
      return false;
    }
  }
  return true;
}

bool _insideScrollable(Element element) => _scrollAxisOf(element) != null;

/// Which way the scroll view around [element] runs, or null if it is not in one.
///
/// The two cases are different defects and were being counted as one. Text past
/// the bottom of a vertical list is below the fold: the screen scrolls to it.
/// Text past the side of a horizontal row is a PEEK - the setup screen's filter
/// row fades its last chip on purpose to say there is more - and counting it as
/// clipped made a deliberate design read as a broken one for as long as the
/// counter has existed.
String? _scrollAxisOf(Element element) {
  String? axis;
  element.visitAncestorElements((Element ancestor) {
    final Widget widget = ancestor.widget;
    if (widget is Scrollable) {
      axis = switch (widget.axisDirection) {
        AxisDirection.left || AxisDirection.right => 'horizontal',
        _ => 'vertical',
      };
      return false;
    }
    return true;
  });
  return axis;
}

String _targetKind(Widget widget) {
  if (widget is ButtonStyleButton) {
    return widget.runtimeType.toString();
  }
  if (widget is IconButton) {
    return 'IconButton';
  }
  if (widget is InkWell) {
    return 'InkWell';
  }
  if (widget is GestureDetector) {
    return 'GestureDetector';
  }
  if (widget is ListTile) {
    return 'ListTile';
  }
  if (widget is Semantics) {
    return 'Semantics';
  }
  return widget.runtimeType.toString();
}

bool _isTapTarget(Widget widget) {
  if (widget is InkWell || widget is InkResponse || widget is GestureDetector) {
    return true;
  }
  if (widget is ButtonStyleButton || widget is IconButton || widget is ListTile) {
    return true;
  }
  if (widget is Semantics && widget.properties.onTap != null) {
    return true;
  }
  return false;
}

/// Renders [build] at [size], writes the PNG, and returns the frame's facts.
Future<AuditFrame> captureSurface(
  WidgetTester tester, {
  required String id,
  required String title,
  required AuditSize size,
  required Future<Widget> Function() build,
  double textScale = 1.0,
  String? note,
  // Some surfaces are a sheet or a dialog: what a person sees is one tap in from
  // the screen that hosts them. The tap runs here, after the host has painted,
  // so the capture is the same tree the app draws rather than a rebuilt copy.
  Future<void> Function(WidgetTester tester)? prepare,
}) async {
  Directory(kAuditOutDir).createSync(recursive: true);

  tester.view.physicalSize = size.size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;

  final List<String> failures = <String>[];
  final FlutterExceptionHandler? previous = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    failures.add(details.exceptionAsString().split('\n').first);
  };

  final GlobalKey boundaryKey = GlobalKey();
  final Widget surface = await build();
  try {
    await tester.pumpWidget(RepaintBoundary(key: boundaryKey, child: surface));
    await tester.pump(const Duration(milliseconds: 16));
    // Asset-backed screens draw nothing until the bytes arrive, and the decode
    // is real async work the fake clock never finishes.
    await settleImages(tester);
    for (int i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    if (prepare != null) {
      await prepare(tester);
      await settleImages(tester);
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }
  } finally {
    FlutterError.onError = previous;
  }
  final Object? pending = tester.takeException();
  if (pending != null) {
    failures.add('$pending'.split('\n').first);
  }

  // ---- facts, read off the tree that just painted -------------------------
  final Set<double> sizes = <double>{};
  final Set<String> colours = <String>{};
  final Set<double> radii = <double>{};
  final List<Map<String, Object?>> clipped = <Map<String, Object?>>[];
  final List<AuditTapTarget> targets = <AuditTapTarget>[];
  final Set<String> seenRects = <String>{};
  int textCount = 0;
  double imageArea = 0;

  final double width = size.width;
  final double height = size.height;

  for (final Element element in tester.allElements) {
    final Widget widget = element.widget;
    final RenderObject? object = element.renderObject;

    if (widget is ClipRRect && widget.borderRadius is BorderRadius) {
      radii.add((widget.borderRadius as BorderRadius).topLeft.x);
    }
    if (widget is DecoratedBox) {
      final Decoration decoration = widget.decoration;
      if (decoration is BoxDecoration && decoration.borderRadius is BorderRadius) {
        radii.add((decoration.borderRadius! as BorderRadius).topLeft.x);
      }
    }
    if (widget is Material && widget.shape is RoundedRectangleBorder) {
      final BorderRadiusGeometry corners =
          (widget.shape! as RoundedRectangleBorder).borderRadius;
      if (corners is BorderRadius) {
        radii.add(corners.topLeft.x);
      }
    }

    if (object is RenderParagraph && object.hasSize) {
      final String plain = object.text.toPlainText();
      // An icon is a Text with one private-use character, so counting it as
      // type reports 11.5, 14.1 and 15.4 as if they were sizes on the screen.
      // They are drawings: excluded from the type measurements, still counted
      // as content boxes for the gap map.
      final bool iconGlyph = _isIconGlyph(plain);
      if (!iconGlyph) {
        textCount += 1;
      }
      final TextStyle? style = object.text.style;
      final double? fontSize = style?.fontSize;
      if (fontSize != null && !iconGlyph) {
        sizes.add(fontSize);
      }
      if (style?.color != null) {
        colours.add(_hex(style!.color!));
      }
      final Rect rect = _rectOf(object);
      // Only a text that nothing scrolls can be "cut by a fixed box". Inside a
      // scroll view a text that runs past its viewport is the peek the audit
      // already names as `scroll: horizontal` or `vertical`, and calling that a
      // clip turned every sideways chip row into 26 defects.
      final String? axis = _scrollAxisOf(element);
      final Rect? cutter = axis == null ? _clippedBy(element, rect) : null;
      final bool offScreen =
          rect.top < -0.5 || rect.left < -0.5 || rect.bottom > height + 0.5 || rect.right > width + 0.5;
      if (offScreen || cutter != null) {
        final String text = object.text.toPlainText();
        clipped.add(<String, Object?>{
          'text': text.length > 48 ? '${text.substring(0, 48)}…' : text,
          'rect': <String, double>{
            'x': _r(rect.left),
            'y': _r(rect.top),
            'w': _r(rect.width),
            'h': _r(rect.height),
          },
          'fontSize': fontSize,
          'inScrollable': _insideScrollable(element),
          // null means nothing scrolls it: the text is cut by a fixed box, and
          // that is the only one of the three that is always a defect.
          'scroll': axis,
          // What the field means, in the name: the text runs past the screen
          // edge or past a fixed box. Neither is automatically a defect - text
          // below the fold of a scroll view is past the edge and perfectly
          // reachable - so [defect] carries that answer and this one does not
          // pretend to. It used to be called `by`, which read like a verdict.
          'beyond': offScreen ? 'screen' : 'box',
          'defect': axis == null,
        });
      }
    }

    if (object is RenderImage && object.hasSize) {
      imageArea += object.size.width * object.size.height;
    }

    if (_isTapTarget(widget) && object is RenderBox && object.hasSize) {
      // A text field's inner editable carries an onTap Semantics node that is
      // the line of text, not the control. The field's own box is what a finger
      // aims at - 48 px tall with its border - while the line inside it is 31,
      // so counting the line reported the name field on the millionaire start
      // screen as a target 13 px under the floor on every size since the
      // instrument was written. Found by asking why one surface had exactly one
      // failing target at nine sizes and no other.
      if (widget is Semantics) {
        bool inTextField = false;
        element.visitAncestorElements((Element ancestor) {
          if (ancestor.widget is TextField || ancestor.widget is EditableText) {
            inTextField = true;
            return false;
          }
          return true;
        });
        if (inTextField) {
          continue;
        }
      }
      // A tile scrolled past the edge of its list still reports the rectangle it
      // would occupy. Cut it to the viewport it is actually painted in, or the
      // button below the list looks like it is sitting on top of the tile.
      Rect rect = _rectOf(object);
      Rect? viewport;
      element.visitAncestorElements((Element ancestor) {
        final RenderObject? box = ancestor.renderObject;
        if (ancestor.widget is Scrollable && box is RenderBox && box.hasSize) {
          viewport = _rectOf(box);
          return false;
        }
        return true;
      });
      if (viewport != null) {
        rect = rect.intersect(viewport!);
        if (rect.width <= 0 || rect.height <= 0) {
          continue;
        }
      }
      final String key = '${_r(rect.left)},${_r(rect.top)},${_r(rect.width)},${_r(rect.height)}';
      // InkWell builds a GestureDetector of its own, so the same rectangle is
      // reached twice; one rectangle is one target.
      if (seenRects.add(key)) {
        targets.add(
          AuditTapTarget(
            width: rect.width,
            height: rect.height,
            left: rect.left,
            top: rect.top,
            kind: _targetKind(widget),
          ),
        );
      }
    }
  }

  // Every content box's vertical span, so the gaps between them can be named.
  final List<List<double>> spans = <List<double>>[];
  for (final Element element in tester.allElements) {
    final RenderObject? object = element.renderObject;
    if (object is! RenderBox || !object.hasSize) {
      continue;
    }
    final Widget widget = element.widget;
    // Text, pictures and things a finger can hit. Not painters: the room's own
    // background is a CustomPaint over the whole screen, and counting it would
    // make every screen look full.
    // A small painter is a drawn control (the timer ring); a full-screen one is
    // the room's background and is not content.
    final bool smallPainter = (widget is CustomPaint || widget is Icon) &&
        object.size.width <= 320 &&
        object.size.height <= 320;
    // A painted surface is content too. The team pills are Containers with a
    // fill and a border, and no text or tap target of their own beyond the
    // label inside: measuring only the label left the pill boxes out of the
    // map, so a gap that the eye reads as 8 px was reported as 24.5. A box
    // that fills nearly the whole screen is the room's background, not content.
    final bool roomBackground =
        object.size.width >= width * 0.9 && object.size.height >= height * 0.9;
    final bool painted = !roomBackground && _paintsSurface(widget);
    final bool content = widget is RichText ||
        widget is Image ||
        _isTapTarget(widget) ||
        smallPainter ||
        painted;
    if (!content) {
      continue;
    }
    final Rect rect = _rectOf(object);
    if (rect.height < 1 || rect.width < 1) {
      continue;
    }
    spans.add(<double>[rect.top, rect.bottom]);
  }
  spans.sort((List<double> a, List<double> b) => a[0].compareTo(b[0]));
  final List<Map<String, Object?>> verticalGaps = <Map<String, Object?>>[];
  double cursor = 0;
  for (final List<double> span in spans) {
    if (span[0] - cursor >= 24) {
      verticalGaps.add(<String, Object?>{
        'from': _r(cursor),
        'to': _r(span[0]),
        'height': _r(span[0] - cursor),
      });
    }
    if (span[1] > cursor) {
      cursor = span[1];
    }
  }
  if (height - cursor >= 24) {
    verticalGaps.add(<String, Object?>{'from': _r(cursor), 'to': _r(height), 'height': _r(height - cursor)});
  }

  final List<Map<String, Object?>> overlaps = <Map<String, Object?>>[];
  for (int i = 0; i < targets.length; i++) {
    for (int j = i + 1; j < targets.length; j++) {
      final AuditTapTarget a = targets[i];
      final AuditTapTarget b = targets[j];
      final double overlapW =
          (a.left + a.width < b.left + b.width ? a.left + a.width : b.left + b.width) -
          (a.left > b.left ? a.left : b.left);
      final double overlapH =
          (a.top + a.height < b.top + b.height ? a.top + a.height : b.top + b.height) -
          (a.top > b.top ? a.top : b.top);
      // A card with a button inside it is nesting, not ambiguity: one rect
      // contains the other, and the inner one wins the touch. Only a partial
      // overlap leaves a finger unsure what it is hitting.
      bool contains(AuditTapTarget outer, AuditTapTarget inner) =>
          inner.left >= outer.left - 0.5 &&
          inner.top >= outer.top - 0.5 &&
          inner.left + inner.width <= outer.left + outer.width + 0.5 &&
          inner.top + inner.height <= outer.top + outer.height + 0.5;
      if (overlapW > 2 && overlapH > 2 && !contains(a, b) && !contains(b, a)) {
        overlaps.add(<String, Object?>{
          'a': a.toJson(),
          'b': b.toJson(),
          'area': _r(overlapW * overlapH),
        });
      }
    }
  }

  // ---- the picture --------------------------------------------------------
  final RenderRepaintBoundary boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late Uint8List png;
  await tester.runAsync(() async {
    final ui.Image shot = await boundary.toImage(pixelRatio: 1);
    final ByteData? data = await shot.toByteData(format: ui.ImageByteFormat.png);
    shot.dispose();
    png = data!.buffer.asUint8List();
  });

  // ---- ink at the edges ---------------------------------------------------
  // The render tree cannot answer "is the title cut": a paragraph's box can sit
  // inside the viewport while its glyphs paint above it. The pixels can. A row
  // or column of bright pixels on the boundary means something is drawn off the
  // screen there.
  final Map<String, int> edgeInk = <String, int>{'top': 0, 'bottom': 0, 'left': 0, 'right': 0};
  int inkColours = 0;
  await tester.runAsync(() async {
    final ui.Codec codec = await ui.instantiateImageCodec(png);
    final ui.Image decoded = (await codec.getNextFrame()).image;
    final ByteData? pixels = await decoded.toByteData(format: ui.ImageByteFormat.rawRgba);
    final int w = decoded.width;
    final int h = decoded.height;
    decoded.dispose();
    if (pixels != null) {
      final Uint8List rgba = pixels.buffer.asUint8List();
      bool bright(int x, int y) {
        final int i = (y * w + x) * 4;
        return rgba[i] + rgba[i + 1] + rgba[i + 2] > 360;
      }

      for (int x = 0; x < w; x++) {
        if (bright(x, 0)) edgeInk['top'] = edgeInk['top']! + 1;
        if (bright(x, h - 1)) edgeInk['bottom'] = edgeInk['bottom']! + 1;
      }
      for (int y = 0; y < h; y++) {
        if (bright(0, y)) edgeInk['left'] = edgeInk['left']! + 1;
        if (bright(w - 1, y)) edgeInk['right'] = edgeInk['right']! + 1;
      }
      // The same buffer, a different question: how many different colours are
      // on this surface at all. Every 97th pixel is enough to separate a
      // painted screen from a flat one by a wide margin.
      final Set<int> distinct = <int>{};
      for (int i = 0; i + 3 < rgba.length; i += 4 * 97) {
        distinct.add((rgba[i] << 16) | (rgba[i + 1] << 8) | rgba[i + 2]);
      }
      inkColours = distinct.length;
    }
  });

  final String stem = textScale == 1.0 ? '$id@${size.label}' : '$id@${size.label}@${(textScale * 100).round()}';
  final String path = '$kAuditOutDir/$stem.png';
  File(path).writeAsBytesSync(png);

  final List<double> sortedSizes = sizes.toList()..sort();
  final List<double> sortedRadii = radii.toList()..sort();
  final AuditFrame frame = AuditFrame(
    id: id,
    title: title,
    size: size,
    textScale: textScale,
    png: path,
    textSizes: sortedSizes,
    textColours: colours.toList()..sort(),
    radii: sortedRadii,
    textCount: textCount,
    clipped: clipped,
    tapTargets: targets,
    overlaps: overlaps,
    verticalGaps: verticalGaps,
    imageShare: imageArea / (width * height),
    failures: failures,
    edgeInk: edgeInk,
    inkColours: inkColours,
    note: note,
  );

  auditIndex.add(frame);
  File('$kAuditOutDir/index.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(
      <String, Object?>{
        'sizes': kAuditSizes.map((AuditSize s) => s.label).toList(),
        'captures': auditIndex.length,
        'frames': auditIndex.map((AuditFrame f) => f.toJson()).toList(),
      },
    ),
  );
  return frame;
}

/// The frames in this run that painted one flat colour, named by surface, size
/// and text scale so a failure says which ones and not merely that one did.
List<String> flatFrames() => auditIndex
    .where((AuditFrame f) => f.inkColours <= 2)
    .map(
      (AuditFrame f) =>
          '${f.id}@${f.size.label}${f.textScale == 1.0 ? '' : '@${(f.textScale * 100).round()}%'}'
          ' (${f.inkColours} colours)',
    )
    .toList();

/// Judged once, at the end of a run.
///
/// The instrument measures everything first and judges once, because an audit
/// that stops at the first bad surface stops measuring the other two hundred.
/// A blank surface is still a finding, and the message names every one of them:
/// a run that says "a frame was blank" and stops is barely better than one that
/// says nothing.
void expectNoFlatFrames() {
  final List<String> flat = flatFrames();
  expect(flat, isEmpty, reason: 'surfaces that painted one flat colour: ${flat.join(', ')}');
}

/// Clears the viewport overrides a capture set, so the next test starts clean.
void resetAuditView(WidgetTester tester) {
  tester.view.resetPhysicalSize();
  tester.view.resetDevicePixelRatio();
  tester.platformDispatcher.clearTextScaleFactorTestValue();
}

/// Whether a widget paints a visible box of its own: a fill that is not
/// transparent, or a border. A plain Container with no decoration does not.
bool _paintsSurface(Widget widget) {
  Decoration? decoration;
  if (widget is DecoratedBox) {
    decoration = widget.decoration;
  } else if (widget is Material) {
    if (widget.type == MaterialType.transparency) {
      return false;
    }
    if ((widget.color ?? const Color(0x00000000)).a == 0) {
      return false;
    }
    return true;
  }
  if (decoration is! BoxDecoration) {
    return false;
  }
  final bool hasBorder = decoration.border != null && decoration.border!.isUniform;
  final Color? fill = decoration.color;
  return hasBorder || (fill != null && fill.a > 0);
}
