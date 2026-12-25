import 'dart:async';

/// Turns a technical error from an extension or the network into words that
/// say what happened.
String plainError(Object? error) {
  if (error is TimeoutException) return 'Took too long to answer';

  final raw = '$error';
  final text = raw.toLowerCase();
  if (text.contains('timeout') || text.contains('timed out')) {
    return 'Took too long to answer';
  }
  if (text.contains('cloudflare') || text.contains('just a moment')) {
    return 'This site wants to check that you are a person';
  }
  if (text.contains('connectionexception') ||
      text.contains('connection error') ||
      text.contains('connection refused') ||
      text.contains('failed host lookup') ||
      text.contains('socketexception') ||
      text.contains('dns error') ||
      text.contains('network is unreachable')) {
    return "Can't reach this site. It may be down or blocked";
  }
  final code = RegExp(r'\b(?:status(?: code)?|http)[:\s]*(\d{3})\b')
      .firstMatch(text)
      ?.group(1);
  if (code == '403' || text.contains('403 forbidden')) {
    return 'This site refused the request (403)';
  }
  if (code == '404') return "This page doesn't exist on the site any more (404)";
  if (code != null && code.startsWith('5')) {
    return 'This site has a problem right now ($code)';
  }

  final clean = raw
      .replaceAll(RegExp(r'\[[A-Za-z]*Exception\]\s*'), '')
      .replaceAll(RegExp(r'^(?:Exception|Error|Bad state):\s*'), '')
      .trim();
  return clean.isEmpty || clean == 'null' ? 'Something went wrong' : clean;
}
