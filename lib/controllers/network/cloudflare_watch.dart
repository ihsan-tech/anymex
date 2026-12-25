import 'package:get/get.dart';

/// Remembers which sites asked for a Cloudflare check, so the page that
/// needed the site can offer it next to the site's name.
class CloudflareWatch {
  CloudflareWatch._();

  /// Site name, such as "mangafire.to", to the address that was refused.
  static final RxMap<String, String> blocked = <String, String>{}.obs;

  /// Sites that a page in front shows itself. They need no pop-up message.
  static Set<String> shown = {};

  static final Map<String, DateTime> _lastMessage = {};

  static String hostOf(String? address) {
    final host = Uri.tryParse(address?.trim() ?? '')?.host.toLowerCase() ?? '';
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  static bool _same(String a, String b) =>
      a.isNotEmpty &&
      b.isNotEmpty &&
      (a == b || a.endsWith('.$b') || b.endsWith('.$a'));

  /// Notes the refusal. True when a pop-up message should tell about it.
  static bool add(String address) {
    final host = hostOf(address);
    if (host.isEmpty) return true;
    blocked[host] = address;
    if (shown.any((site) => _same(site, host))) return false;
    final last = _lastMessage[host];
    final now = DateTime.now();
    if (last != null && now.difference(last) < const Duration(seconds: 20)) {
      return false;
    }
    _lastMessage[host] = now;
    return true;
  }

  static bool isBlocked(String? siteAddress) {
    final site = hostOf(siteAddress);
    return blocked.keys.any((host) => _same(site, host));
  }

  static void solved(String? address) {
    final site = hostOf(address);
    blocked.removeWhere((host, _) => _same(site, host));
    _lastMessage.removeWhere((host, _) => _same(site, host));
  }
}
