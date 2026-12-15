/// Where the app looks for the newest release.
///
/// `releases/latest/download/` needs no token and always answers with the newest
/// published release, so the URL never changes and the app never has to be told
/// about a new version.
const String kUpdateManifestUrl =
    'https://github.com/elbotsh-instinct/family-quiz-flutter/releases/latest/download/update.json';
