import 'dart:convert';

/// The fixed bank the «الطريق» goldens draw from.
///
/// These goldens used to read the live bank, so every content batch moved their
/// pixels: the picture payload alone reddened four of them by changing which
/// question the seeded deal landed on. A golden that reads the live bank is
/// testing the bank. This one is fixed, and it is built to hold the shapes the
/// card has to survive:
///
///   * easy: a picture question, and a question whose four options are long
///     enough to wrap on a 320dp phone;
///   * medium: one plain question, the ordinary card at both widths;
///   * hard: one plain question, for the wrong-answer verdict.
///
/// One question per tier where the pick has to be deterministic, because the
/// game deals a random row of the tier and two plain questions would make the
/// golden depend on the draw. The image refs are real refs from
/// `assets/bank/img`, since the loader drops a question whose pictures resolve
/// to nothing and would silently empty the picture golden.
String roadPinnedBankJson() {
  const List<String> longChoices = <String>[
    'المملكة العربية السعودية وجمهورية مصر العربية',
    'الجمهورية الجزائرية الديمقراطية الشعبية وتونس',
    'المملكة المغربية والجمهورية الإسلامية الموريتانية',
    'جمهورية السودان وجمهورية جنوب السودان',
  ];
  const List<String> plainChoices = <String>[
    'الإسكندرية',
    'بورسعيد',
    'دمياط',
    'السويس',
  ];

  Map<String, Object?> row(
    String id,
    String q,
    List<String> ch,
    String a, {
    List<String>? imgs,
    List<String>? ialt,
  }) {
    final Map<String, Object?> row = <String, Object?>{
      'id': id,
      'q': q,
      'ch': ch,
      'a': a,
    };
    if (imgs != null) {
      row['imgs'] = imgs;
    }
    if (ialt != null) {
      row['ialt'] = ialt;
    }
    return row;
  }

  return jsonEncode(<String, Object?>{
    'version': 'road-pinned-goldens',
    'cats': <Map<String, Object?>>[
      <String, Object?>{
        'name': 'الطريق',
        'easy': <Map<String, Object?>>[
          row(
            'rp-e1',
            'أي دولة هذا علمها؟',
            <String>['الإمارات', 'الكويت', 'قطر', 'البحرين'],
            'الإمارات',
            imgs: <String>['fl/ae'],
            ialt: <String>['علم'],
          ),
          row(
            'rp-e2',
            'أي دولتين تشترك في أطول حدود برية في العالم؟',
            longChoices,
            longChoices.first,
          ),
        ],
        'medium': <Map<String, Object?>>[
          row(
            'rp-m1',
            'أي مدينة مصرية تقع على البحر المتوسط عند مدخل قناة السويس؟',
            plainChoices,
            'بورسعيد',
          ),
        ],
        'hard': <Map<String, Object?>>[
          row(
            'rp-h1',
            'أي مدينة مصرية تشتهر بميناءها على البحر الأحمر؟',
            <String>['السويس', 'أسوان', 'الأقصر', 'المنيا'],
            'السويس',
          ),
        ],
      },
    ],
  });
}
