import 'package:flutter/services.dart';

import 'sound_synth.dart';

/// قناة التشغيل الأصلية (أندرويد MediaPlayer في MainActivity).
/// من غير حزم خارجية، فمفيش خطر compileSdk/AGP من مكتبة صوت.
abstract class AudioBackend {
  Future<void> playSfx(String name, Uint8List wav, double volume);
  Future<void> startMusic(Uint8List wav, double volume);
  Future<void> setMusicVolume(double volume);
  Future<void> stopMusic();
}

class ChannelAudioBackend implements AudioBackend {
  static const _channel = MethodChannel('erd_betklm/audio');

  Future<void> _call(String method, [Map<String, Object?>? args]) async {
    try {
      await _channel.invokeMethod<void>(method, args);
    } catch (_) {
      // الصوت عمره ما يوقّع اللعب: أي فشل تشغيل بيعدي في صمت.
    }
  }

  @override
  Future<void> playSfx(String name, Uint8List wav, double volume) =>
      _call('playSfx', {'name': name, 'bytes': wav, 'volume': volume});

  @override
  Future<void> startMusic(Uint8List wav, double volume) =>
      _call('startMusic', {'bytes': wav, 'volume': volume});

  @override
  Future<void> setMusicVolume(double volume) =>
      _call('setMusicVolume', {'volume': volume});

  @override
  Future<void> stopMusic() => _call('stopMusic');
}

/// مدير صوت اللعبة: موسيقى خلفية + مؤثرات، مع توطية الموسيقى
/// أثناء مكالمة الصوت الأونلاين عشان ما تزعجش المايك والكلام.
class GameAudio {
  GameAudio({AudioBackend? backend})
    : _backend = backend ?? ChannelAudioBackend();

  static final GameAudio instance = GameAudio();

  final AudioBackend _backend;
  final Map<String, Uint8List> _cache = {};

  bool musicOn = true;
  bool sfxOn = true;
  bool _ducked = false;
  bool _musicPlaying = false;

  static const double musicVolume = 0.32;
  static const double duckedVolume = 0.07;
  static const double sfxVolume = 0.9;

  double get _effectiveMusicVolume => _ducked ? duckedVolume : musicVolume;
  bool get musicPlaying => _musicPlaying;
  bool get ducked => _ducked;

  Uint8List _bytes(GameSound sound, int variant) {
    final key = '${sound.name}_$variant';
    return _cache.putIfAbsent(key, () => synthSound(sound, variant: variant));
  }

  void play(GameSound sound, {int variant = 0}) {
    if (!sfxOn) return;
    _backend.playSfx(
      '${sound.name}_$variant',
      _bytes(sound, variant),
      sfxVolume,
    );
  }

  Future<void> startMusic() async {
    if (!musicOn || _musicPlaying) return;
    _musicPlaying = true;
    final wav = _cache.putIfAbsent('music_loop', synthMusicLoop);
    await _backend.startMusic(wav, _effectiveMusicVolume);
  }

  Future<void> stopMusic() async {
    if (!_musicPlaying) return;
    _musicPlaying = false;
    await _backend.stopMusic();
  }

  /// مكالمة صوت شغالة: الموسيقى تتوطى جدًا، وترجع بعدها.
  void setDucked(bool ducked) {
    if (_ducked == ducked) return;
    _ducked = ducked;
    if (_musicPlaying) _backend.setMusicVolume(_effectiveMusicVolume);
  }

  void applySettings({required bool music, required bool sfx}) {
    sfxOn = sfx;
    musicOn = music;
    if (music) {
      startMusic();
    } else {
      stopMusic();
    }
  }
}
