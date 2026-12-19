import 'package:http/http.dart' as http;
import '../models/scan_models.dart';
import 'go_engine_bridge.dart';

class SpecializedSource {
  final String id;
  final String nameFa;
  final String nameEn;
  final String category; // proxyip | cleanip | cidr | ipv6
  final String url;
  final String defaultCountry;
  final int maxPerCidr;

  const SpecializedSource({
    required this.id,
    required this.nameFa,
    required this.nameEn,
    required this.category,
    required this.url,
    this.defaultCountry = 'CF',
    this.maxPerCidr = 64,
  });
}

class RemoteSyncService {
  static const String globalListUrl =
      'https://raw.githubusercontent.com/FoolVPN-ID/Nautica/main/proxyList.txt';

  static String countryListUrl(String countryCode) =>
      'https://raw.githubusercontent.com/NiREvil/vless/main/sub/country_proxies/${countryCode.toUpperCase()}.txt';

  /// Curated specialized Cloudflare ProxyIP, Clean IP, and official CIDR feeds.
  static const List<SpecializedSource> specializedSources = [
    SpecializedSource(
      id: 'nautica_global',
      nameFa: 'استخر جهانی ProxyIP (Nautica)',
      nameEn: 'Nautica Global ProxyIP Pool',
      category: 'proxyip',
      url: 'https://raw.githubusercontent.com/FoolVPN-ID/Nautica/main/proxyList.txt',
      defaultCountry: 'XX',
    ),
    SpecializedSource(
      id: 'bpb_proxyip',
      nameFa: 'مخزن تخصصی ProxyIP (BPB)',
      nameEn: 'BPB Community ProxyIPs',
      category: 'proxyip',
      url: 'https://raw.githubusercontent.com/bia-pain-bache/BPB-Worker-Panel/main/docs/proxyip.txt',
      defaultCountry: 'XX',
    ),
    SpecializedSource(
      id: 'cf_official_v4',
      nameFa: 'رنج‌های رسمی IPv4 کلودفلر',
      nameEn: 'Cloudflare Official IPv4 CIDRs',
      category: 'cidr',
      url: 'https://www.cloudflare.com/ips-v4',
      defaultCountry: 'CF',
      maxPerCidr: 32,
    ),
    SpecializedSource(
      id: 'cf_official_v6',
      nameFa: 'رنج‌های رسمی IPv6 کلودفلر',
      nameEn: 'Cloudflare Official IPv6 CIDRs',
      category: 'ipv6',
      url: 'https://www.cloudflare.com/ips-v6',
      defaultCountry: 'CF',
      maxPerCidr: 24,
    ),
    SpecializedSource(
      id: 'ircf_clean_v4',
      nameFa: 'رنج‌های آی‌پی تمیز IRCF',
      nameEn: 'IRCF Clean CF IPv4 Ranges',
      category: 'cleanip',
      url: 'https://raw.githubusercontent.com/ircfspace/cf-ip-ranges/main/export.ipv4',
      defaultCountry: 'CF',
      maxPerCidr: 32,
    ),
    SpecializedSource(
      id: 'vfarid_clean_v4',
      nameFa: 'منبع آی‌پی تمیز کلودفلر (Vfarid)',
      nameEn: 'Vfarid CF Clean IPv4 Pool',
      category: 'cleanip',
      url: 'https://raw.githubusercontent.com/vfarid/cf-ip-scanner/main/ipv4.txt',
      defaultCountry: 'CF',
      maxPerCidr: 32,
    ),
    SpecializedSource(
      id: 'cfscanner_local',
      nameFa: 'لیست آی‌پی تمیز CFScanner',
      nameEn: 'CFScanner Clean Edge List',
      category: 'cleanip',
      url: 'https://raw.githubusercontent.com/MortezaBashsiz/CFScanner/main/config/cf.local.iplist',
      defaultCountry: 'CF',
      maxPerCidr: 32,
    ),
  ];

  static const Map<String, String> _headers = {
    'User-Agent': 'miliscanner/2.0',
  };

  /// Fetches the latest country-specific ProxyIP list.
  Future<List<ProxyTarget>> fetchForCountry(String countryCode) async {
    final cc = countryCode.toUpperCase();
    final uri = Uri.parse(countryListUrl(cc));
    final resp = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode} while fetching $cc list');
    }
    return GoEngineBridge.parseRawTargets(
      resp.body,
      defaultCountry: cc,
      defaultPorts: const [443],
    );
  }

  /// Fetches a specialized curated source.
  Future<List<ProxyTarget>> fetchSpecializedSource(
    SpecializedSource source, {
    List<int> defaultPorts = const [443],
    int? maxPerCidr,
  }) async {
    final resp = await http
        .get(Uri.parse(source.url), headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode} for ${source.id}');
    }
    return GoEngineBridge.parseRawTargets(
      resp.body,
      defaultCountry: source.defaultCountry,
      defaultPorts: defaultPorts,
      maxPerCidr: maxPerCidr ?? source.maxPerCidr,
    );
  }

  /// Fetches raw text from Cloudflare official IPv4 CIDR list for Manual Clean Scanner.
  Future<String> fetchOfficialCloudflareCidrs({bool ipv6 = false}) async {
    final url = ipv6
        ? 'https://www.cloudflare.com/ips-v6'
        : 'https://www.cloudflare.com/ips-v4';
    final resp = await http
        .get(Uri.parse(url), headers: _headers)
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    return resp.body.trim();
  }

  /// Fetches the full multi-country ProxyIP list.
  Future<List<ProxyTarget>> fetchGlobalList() async {
    final resp = await http
        .get(Uri.parse(globalListUrl), headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode} while fetching the global list');
    }
    return GoEngineBridge.parseRawTargets(
      resp.body,
      defaultCountry: 'XX',
      defaultPorts: const [443],
    );
  }

  /// Fetches any custom raw text/CSV URL provided by the user.
  Future<List<ProxyTarget>> fetchCustomUrl(
    String url, {
    String defaultCountry = 'CUSTOM',
    int maxPerCidr = 64,
  }) async {
    final resp = await http
        .get(Uri.parse(url.trim()), headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    return GoEngineBridge.parseRawTargets(
      resp.body,
      defaultCountry: defaultCountry,
      defaultPorts: const [443],
      maxPerCidr: maxPerCidr,
    );
  }
}
