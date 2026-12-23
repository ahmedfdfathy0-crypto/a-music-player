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

  group('isNewerVersion', () {
    test('compares dotted versions', () {
      expect(isNewerVersion('3.1.0', '3.0.3'), isTrue);
      expect(isNewerVersion('v3.1.0', '3.0.3'), isTrue);
      expect(isNewerVersion('3.0.3', '3.1.0'), isFalse);
      expect(isNewerVersion('3.1.0', '3.1.0'), isFalse);
      expect(isNewerVersion('3.1.1', '3.1'), isTrue);
    });
  });

  test('downloadPercent never divides by zero', () {
    expect(downloadPercent(5, 0), 0);
    expect(downloadPercent(5, 10), 50);
    expect(downloadPercent(10, 10), 100);
    expect(downloadPercent(12, 10), 100);
  });
}
