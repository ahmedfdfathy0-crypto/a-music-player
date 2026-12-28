/// Audio source providers shown in the app.
///
/// The player stays local-first: local device audio is always the primary
/// provider; online/radio/download are optional providers layered on top.
enum AudioProviderKind { local, online, radio, download }

class AudioProviderSpec {
  const AudioProviderSpec({
    required this.kind,
    required this.label,
    required this.iconName,
  });

  final AudioProviderKind kind;
  final String label;
  final String iconName;

  static const local = AudioProviderSpec(
    kind: AudioProviderKind.local,
    label: 'Local library',
    iconName: 'library_music',
  );
  static const online = AudioProviderSpec(
    kind: AudioProviderKind.online,
    label: 'Online catalog',
    iconName: 'public',
  );
  static const radio = AudioProviderSpec(
    kind: AudioProviderKind.radio,
    label: 'Internet radio',
    iconName: 'radio',
  );
  static const download = AudioProviderSpec(
    kind: AudioProviderKind.download,
    label: 'Download',
    iconName: 'download',
  );

  static const all = <AudioProviderSpec>[local, online, radio, download];
}
