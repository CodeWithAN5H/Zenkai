import 'package:flutter_test/flutter_test.dart';
import 'package:zenkai/data/api/github_releases_client.dart';
import 'package:zenkai/data/models/models.dart';

void main() {
  group('Version comparison', () {
    test('detects newer versions', () {
      expect(GitHubReleasesClient.isNewer('0.2.0', '0.1.0'), isTrue);
      expect(GitHubReleasesClient.isNewer('1.0.0', '0.9.9'), isTrue);
      expect(GitHubReleasesClient.isNewer('0.1.1', '0.1.0'), isTrue);
      expect(GitHubReleasesClient.isNewer('0.1.0', '0.1.0'), isFalse);
      expect(GitHubReleasesClient.isNewer('0.0.9', '0.1.0'), isFalse);
    });
  });

  group('Models', () {
    test('parses Anime from AniList JSON', () {
      final anime = Anime.fromJson({
        'id': 21,
        'title': {'romaji': 'One Piece', 'english': 'One Piece', 'native': 'ワンピース'},
        'coverImage': {'extraLarge': 'https://example.com/cover.jpg'},
        'bannerImage': 'https://example.com/banner.jpg',
        'format': 'TV',
        'episodes': 1000,
        'duration': 24,
        'averageScore': 89,
        'status': 'RELEASING',
        'season': 'FALL',
        'seasonYear': 1999,
        'genres': ['Action', 'Adventure'],
        'description': '<p>Pirate story</p>',
        'studios': {'nodes': [{'name': 'Toei Animation'}]},
      });
      expect(anime.id, 21);
      expect(anime.title, 'One Piece');
      expect(anime.score, 8.9);
      expect(anime.studio, 'Toei Animation');
      expect(anime.description, 'Pirate story');
      expect(anime.isAiring, isTrue);
      expect(anime.seasonLabel, 'Fall 1999');
    });

    test('round-trips watch progress', () {
      const p = WatchProgress(
        animeId: 5,
        title: 'Test',
        episode: 3,
        episodeTitle: 'Episode 3',
        positionMs: 60000,
        durationMs: 1440000,
        updatedAt: 123,
      );
      final copy = WatchProgress.fromJson(p.toJson());
      expect(copy.animeId, 5);
      expect(copy.episode, 3);
      expect(copy.positionMs, 60000);
      expect(copy.fraction, closeTo(1 / 24, 0.001));
    });

    test('round-trips settings', () {
      const s = AppSettings(oledBlack: true, defaultQuality: '720p');
      final copy = AppSettings.fromJson(s.toJson());
      expect(copy.oledBlack, isTrue);
      expect(copy.defaultQuality, '720p');
      expect(copy.autoPlayNext, isTrue);
    });
  });
}
