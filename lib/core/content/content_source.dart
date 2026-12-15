/// Where the app looks for the newest content pack.
///
/// Same origin the HTML page already reads `bank.json` from, so the page and the
/// app can never disagree about which bank is current. No token: the site is
/// public, which is what makes a content release a commit and nothing else.
const String kContentManifestUrl =
    'https://elbotsh-instinct.github.io/family-quiz-bank/content.json';
