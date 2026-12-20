/// Where the app looks for the newest content pack.
///
/// Same origin the HTML page already reads `bank.json` from, so the page and the
/// app can never disagree about which bank is current. No token: the site is
/// public, which is what makes a content release a commit and nothing else.
const String kContentManifestUrl =
    'https://elbotsh-instinct.github.io/family-quiz-bank/content.json';

/// The split index: one entry per category, each with its own hash, published
/// beside the zip that older builds still read.
///
/// The app tries this first and falls back to [kContentManifestUrl] while the
/// publisher has not written it yet, so the move to split publishes cannot
/// leave a phone with no way to get new questions.
const String kContentIncrementalManifestUrl =
    'https://elbotsh-instinct.github.io/family-quiz-bank/content-v2.json';
