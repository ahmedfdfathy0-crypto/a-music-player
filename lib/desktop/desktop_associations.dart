import 'dart:io';

/// Extensions offered in "Open with" and the Windows Default Apps page.
const List<String> _audioExtensions = [
  '.mp3', '.flac', '.m4a', '.aac', '.ogg', '.opus', '.wav', '.aiff', '.aif',
  '.ape', '.wv', '.wma', '.mka',
];

const String _progId = 'AMusic.AudioFile';

/// Registers A for audio files in the current user's registry.
///
/// It never changes the user's default player: it only makes A show up in
/// "Open with" and in Settings > Default apps, where the user picks it. No
/// administrator rights are needed (HKCU only).
Future<void> registerWindowsAudioAssociations() async {
  if (!Platform.isWindows) return;
  try {
    final exe = Platform.resolvedExecutable;
    final appKey = exe.split(Platform.pathSeparator).last;
    final commandKey =
        r'HKCU\Software\Classes\Applications\' '$appKey' r'\shell\open\command';
    final existing = await Process.run('reg', ['query', commandKey, '/ve']);
    if ('${existing.stdout}'.contains(exe)) return;

    final escaped = exe.replaceAll("'", "''");
    final extensions = _audioExtensions.map((e) => "'$e'").join(',');
    final script = '''
\$ErrorActionPreference = 'SilentlyContinue'
\$exe = '$escaped'
\$exts = @($extensions)
\$open = '"' + \$exe + '" "%1"'
New-Item -Force 'HKCU:\\Software\\Classes\\Applications\\$appKey\\shell\\open\\command' | Out-Null
Set-Item 'HKCU:\\Software\\Classes\\Applications\\$appKey\\shell\\open\\command' -Value \$open
Set-ItemProperty 'HKCU:\\Software\\Classes\\Applications\\$appKey' -Name ApplicationName -Value 'A Music Player'
Set-ItemProperty 'HKCU:\\Software\\Classes\\Applications\\$appKey' -Name ApplicationIcon -Value ('"' + \$exe + '",0')
New-Item -Force 'HKCU:\\Software\\Classes\\Applications\\$appKey\\SupportedTypes' | Out-Null
foreach (\$ext in \$exts) {
  Set-ItemProperty 'HKCU:\\Software\\Classes\\Applications\\$appKey\\SupportedTypes' -Name \$ext -Value ''
}
New-Item -Force 'HKCU:\\Software\\Classes\\$_progId\\shell\\open\\command' | Out-Null
Set-Item 'HKCU:\\Software\\Classes\\$_progId\\shell\\open\\command' -Value \$open
New-Item -Force 'HKCU:\\Software\\Classes\\$_progId\\DefaultIcon' | Out-Null
Set-Item 'HKCU:\\Software\\Classes\\$_progId\\DefaultIcon' -Value ('"' + \$exe + '",0')
\$cap = 'HKCU:\\Software\\AMusic\\Capabilities'
New-Item -Force \$cap | Out-Null
Set-ItemProperty \$cap -Name ApplicationName -Value 'A Music Player'
Set-ItemProperty \$cap -Name ApplicationDescription -Value 'مشغل موسيقى A'
New-Item -Force (\$cap + '\\FileAssociations') | Out-Null
foreach (\$ext in \$exts) {
  Set-ItemProperty (\$cap + '\\FileAssociations') -Name \$ext -Value '$_progId'
}
New-Item -Force 'HKCU:\\Software\\RegisteredApplications' | Out-Null
Set-ItemProperty 'HKCU:\\Software\\RegisteredApplications' -Name 'A Music Player' -Value 'Software\\AMusic\\Capabilities'
''';
    await Process.run(
      'powershell.exe',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', script],
    );
  } catch (_) {
    // Associations are a convenience: never let them break startup.
  }
}
