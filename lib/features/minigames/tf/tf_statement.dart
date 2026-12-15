import 'package:flutter/foundation.dart';

/// One sentence for «صح أو غلط بالسرعة», and whether it is true.
@immutable
class TfStatement {
  const TfStatement(this.text, this.isTrue);

  final String text;
  final bool isTrue;
}
