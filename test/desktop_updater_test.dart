import 'package:flutter_test/flutter_test.dart';

import 'package:a_music_player/desktop/desktop_updater.dart';

void main() {
  group('selectWindowsAsset', () {
    final assets = <dynamic>[
      {
        'name': 'A-Music-3.1.0-windows-x64.zip',
        'browser_download_url': 'https://example.test/x64.zip',
        'digest': 'sha256:AAAA',
        'size': 10,
      },
      {
        'name': 'A-Music-3.1.0-android-arm64-v8a.apk',
        'browser_download_url': 'https://example.test/app.apk',
      },
      {
        'name': 'A-Music-3.1.0-windows-arm64.zip',
        'browser_download_url': 'https://example.test/arm64.zip',
        'size': 11,
      },
    ];

    test('picks the build that matches the machine', () {
      expect(selectWindowsAsset(assets, 'x64')?.name,
          'A-Music-3.1.0-windows-x64.zip');
      expect(selectWindowsAsset(assets, 'arm64')?.name,
          'A-Music-3.1.0-windows-arm64.zip');
    });

    test('ARM64 falls back to the emulated x64 build', () {
      final x64Only = [
        {
          'name': 'A-Music-3.1.0-windows-x64.zip',
          'browser_download_url': 'https://example.test/x64.zip',
        },
      ];
      final asset = selectWindowsAsset(x64Only, 'arm64');
      expect(asset?.name, 'A-Music-3.1.0-windows-x64.zip');
      expect(asset?.emulated, isTrue);
    });

    test('x64 never falls back to an ARM64 build', () {
      final arm64Only = [
        {
          'name': 'A-Music-3.1.0-windows-arm64.zip',
          'browser_download_url': 'https://example.test/arm64.zip',
        },
      ];
      expect(selectWindowsAsset(arm64Only, 'x64'), isNull);

      final neutral = [
        ...arm64Only,
        {
          'name': 'A-Music-3.1.0-windows.zip',
          'browser_download_url': 'https://example.test/neutral.zip',
        },
      ];
      expect(selectWindowsAsset(neutral, 'x64')?.name,
          'A-Music-3.1.0-windows.zip');
    });

    test('prefers the setup EXE over the portable ZIP', () {
      final assets = [
        {
          'name': 'A-Music-3.2.1-windows-x64.zip',
          'browser_download_url': 'https://example.test/win.zip',
        },
        {
          'name': 'A-Music-3.2.1-windows-x64-setup.exe',
          'browser_download_url': 'https://example.test/win-setup.exe',
        },
      ];
      expect(
        selectWindowsAsset(assets, 'x64')?.url,
        'https://example.test/win-setup.exe',
      );
    });

    test('ignores Android APKs and empty lists', () {
      final apkOnly = [
        {'name': 'app-arm64-v8a-release.apk'},
      ];
      expect(selectWindowsAsset(apkOnly, 'x64'), isNull);
      expect(selectWindowsAsset(<dynamic>[], 'x64'), isNull);
    });
  });

  group('normalizeDigest', () {
    test('strips the sha256 prefix and lower-cases', () {
      expect(normalizeDigest('sha256:ABCDEF'), 'abcdef');
      expect(normalizeDigest('ABCDEF'), 'abcdef');
      expect(normalizeDigest(null), '');
    });
  });

  group('isSafeArchivePath', () {
    test('accepts paths inside the archive', () {
      expect(isSafeArchivePath('A.exe'), isTrue);
      expect(isSafeArchivePath('data/flutter_assets/a/b.json'), isTrue);
    });

    test('rejects traversal and absolute paths', () {
      expect(isSafeArchivePath('../evil.dll'), isFalse);
      expect(isSafeArchivePath('data/../../evil.dll'), isFalse);
      expect(isSafeArchivePath('/etc/passwd'), isFalse);
      expect(isSafeArchivePath(r'C:\Windows\evil.dll'), isFalse);
      expect(isSafeArchivePath(''), isFalse);
    });
  });

  group('selectReleaseForUpdate', () {
    final winZip = {
      'name': 'A-Music-3.2.0-windows-x64.zip',
      'browser_download_url': 'https://example.test/win.zip',
    };

    test('a stable build never gets a prerelease', () {
      final releases = [
        {'tag_name': 'v3.2.0-beta.1', 'prerelease': true, 'assets': [winZip]},
        {
          'tag_name': 'v3.0.3',
          'prerelease': false,
          'assets': [
            {'name': 'app-arm64-v8a-release.apk'},
          ],
        },
      ];
      expect(
        selectReleaseForUpdate(releases,
            architecture: 'x64', currentVersion: '3.0.2'),
        isNull,
      );
    });

    test('a beta build can move to the next beta', () {
      final releases = [
        {'tag_name': 'v3.2.0-beta.1', 'prerelease': true, 'assets': [winZip]},
        {'tag_name': 'v3.0.3', 'prerelease': false, 'assets': <dynamic>[]},
      ];
      final choice = selectReleaseForUpdate(releases,
          architecture: 'x64', currentVersion: '3.1.0');
      expect(choice?.version, '3.2.0-beta.1');
      expect(choice?.prerelease, isTrue);
    });

    test('stable releases are preferred when they are newer', () {
      final releases = [
        {'tag_name': 'v3.2.0-beta.1', 'prerelease': true, 'assets': [winZip]},
        {
          'tag_name': 'v3.1.0',
          'prerelease': false,
          'assets': [
            {
              'name': 'A-Music-3.1.0-windows-x64.zip',
              'browser_download_url': 'https://example.test/stable.zip',
            },
          ],
        },
      ];
      final choice = selectReleaseForUpdate(releases,
          architecture: 'x64', currentVersion: '3.0.3');
      expect(choice?.version, '3.1.0');
      expect(choice?.prerelease, isFalse);
    });

    test('nothing newer means no choice, even if older releases have assets',
        () {
      final releases = [
        {'tag_name': 'v3.2.0-beta.1', 'prerelease': true, 'assets': [winZip]},
      ];
      expect(
        selectReleaseForUpdate(releases,
            architecture: 'x64', currentVersion: '3.2.0'),
        isNull,
      );
    });
  });

  group('isNewerVersion', () {
    test('compares dotted versions', () {
      expect(isNewerVersion('3.1.0', '3.0.3'), isTrue);
      expect(isNewerVersion('v3.1.0', '3.0.3'), isTrue);
      expect(isNewerVersion('3.0.3', '3.1.0'), isFalse);
      expect(isNewerVersion('3.1.0', '3.1.0'), isFalse);
      expect(isNewerVersion('3.1.1', '3.1'), isTrue);
    });

    test('orders prereleases with semver rules', () {
      expect(isNewerVersion('3.2.0', '3.2.0-beta.2'), isTrue);
      expect(isNewerVersion('3.2.0-beta.2', '3.2.0-beta.1'), isTrue);
      expect(isNewerVersion('3.2.0-beta.1', '3.2.0-beta.2'), isFalse);
      expect(isNewerVersion('3.2.0-beta.10', '3.2.0-beta.2'), isTrue);
      expect(isNewerVersion('3.2.0-beta.1', '3.2.0-alpha.9'), isTrue);
      expect(isNewerVersion('3.2.0-beta', '3.2.0-beta.1'), isFalse);
      expect(isNewerVersion('3.2.0+build.5', '3.2.0'), isFalse);
      expect(isNewerVersion('v3.2.1', '3.2.0'), isTrue);
    });
  });

  test('downloadPercent never divides by zero', () {
    expect(downloadPercent(5, 0), 0);
    expect(downloadPercent(5, 10), 50);
    expect(downloadPercent(10, 10), 100);
    expect(downloadPercent(12, 10), 100);
  });
}
