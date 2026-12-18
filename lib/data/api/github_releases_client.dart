import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/models.dart';

class UpdateCheckException implements Exception {
  final String message;
  const UpdateCheckException(this.message);
  @override
  String toString() => message;
}

/// Reads official releases from the Zenkai GitHub repository.
class GitHubReleasesClient {
  static const owner = 'CodeWithAN5H';
  static const repo = 'Zenkai';
  static const latestUrl = 'https://api.github.com/repos/$owner/$repo/releases/latest';
  static const releasesUrl = 'https://api.github.com/repos/$owner/$repo/releases';

  final http.Client _http;
  GitHubReleasesClient([http.Client? client]) : _http = client ?? http.Client();

  Future<ReleaseInfo?> latestRelease({required String currentVersion}) async {
    http.Response res;
    try {
      res = await _http.get(
        Uri.parse(latestUrl),
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'Zenkai-App',
        },
      ).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const UpdateCheckException('GitHub did not respond in time. Check your connection and try again.');
    } catch (_) {
      throw const UpdateCheckException('Could not reach GitHub. Check your internet connection.');
    }

    if (res.statusCode == 404) {
      // Repository has no published release yet.
      return null;
    }
    if (res.statusCode == 403 || res.statusCode == 429) {
      final remaining = res.headers['x-ratelimit-remaining'];
      throw UpdateCheckException(remaining == '0'
          ? 'GitHub API rate limit reached. Try again in a few minutes.'
          : 'GitHub refused the update request (HTTP ${res.statusCode}).');
    }
    if (res.statusCode != 200) {
      throw UpdateCheckException('GitHub returned an unexpected response (HTTP ${res.statusCode}).');
    }

    dynamic json;
    try {
      json = jsonDecode(res.body);
    } catch (_) {
      throw const UpdateCheckException('GitHub returned an invalid release response.');
    }
    if (json is! Map) {
      throw const UpdateCheckException('GitHub returned an invalid release response.');
    }
    final tag = json['tag_name']?.toString();
    if (tag == null || tag.isEmpty) {
      throw const UpdateCheckException('The latest GitHub release has no version tag.');
    }
    final version = tag.replaceFirst(RegExp(r'^v'), '');
    final assets = ((json['assets'] as List?) ?? const []).whereType<Map>().toList();

    // Pick the asset for this platform.
    Map? chosen;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      for (final a in assets) {
        final name = (a['name']?.toString() ?? '').toLowerCase();
        if (name.endsWith('.apk')) {
          chosen = a;
          break;
        }
      }
    } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      for (final a in assets) {
        final name = (a['name']?.toString() ?? '').toLowerCase();
        if (name.endsWith('.exe') || name.endsWith('.msix') || name.endsWith('.zip')) {
          chosen = a;
          break;
        }
      }
    }

    return ReleaseInfo(
      tagName: tag,
      version: version,
      name: json['name']?.toString() ?? 'Zenkai $version',
      notes: json['body']?.toString() ?? '',
      htmlUrl: json['html_url']?.toString() ?? 'https://github.com/$owner/$repo/releases',
      publishedAt: DateTime.tryParse(json['published_at']?.toString() ?? ''),
      assetName: chosen?['name']?.toString(),
      assetUrl: chosen?['browser_download_url']?.toString(),
      assetSizeBytes: (chosen?['size'] as num?)?.toInt(),
    );
  }

  /// Compares semver strings. Returns true if [available] is newer than [current].
  static bool isNewer(String available, String current) {
    List<int> parse(String v) {
      final core = v.split('+').first.split('-').first;
      final parts = core.split('.').map((p) => int.tryParse(p) ?? 0).toList();
      while (parts.length < 3) {
        parts.add(0);
      }
      return parts;
    }

    final a = parse(available);
    final c = parse(current);
    for (var i = 0; i < 3; i++) {
      if (a[i] != c[i]) return a[i] > c[i];
    }
    return false;
  }
}
