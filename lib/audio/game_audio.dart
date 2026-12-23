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

/// مدير صوت اللعبة: موسيقى خلفية هادية للمحلي والقوائم + مؤثرات.
/// أونلاين الموسيقى مقفولة تمامًا طول ما اللاعب جوه غرفة (قرار
/// أحمد 2026-12-23: المايك مفتوح والكلام هو الأساس)، والمؤثرات
/// بتفضل بمستوى أوطى عشان ما تزحمش الصوت ولا تعمل صدى.
class GameAudio {
  GameAudio({AudioBackend? backend})
    : _backend = backend ?? ChannelAudioBackend();

  static final GameAudio instance = GameAudio();

  final AudioBackend _backend;
  final Map<String, Uint8List> _cache = {};

  bool musicOn = true;
  bool sfxOn = true;
  bool _inOnlineRoom = false;
  bool _musicPlaying = false;

  /// مستوى الموسيقى المحلية: واطي عمدًا (كانت 0.32 واشتكى اللاعبون
  /// إنها مزعجة)، خلفية خفيفة مش عرض.
  static const double musicVolume = 0.15;
  static const double sfxVolume = 0.9;

  /// مؤثرات أونلاين أوطى عشان المايك المفتوح.
  static const double onlineSfxVolume = 0.45;

  bool get musicPlaying => _musicPlaying;
  bool get inOnlineRoom => _inOnlineRoom;
  double get _effectiveSfxVolume =>
      _inOnlineRoom ? onlineSfxVolume : sfxVolume;

  Uint8List _bytes(GameSound sound, int variant) {
    final key = '${sound.name}_$variant';
    return _cache.putIfAbsent(key, () => synthSound(sound, variant: variant));
  }

  void play(GameSound sound, {int variant = 0}) {
    if (!sfxOn) return;
    _backend.playSfx(
      '${sound.name}_$variant',
      _bytes(sound, variant),
      _effectiveSfxVolume,
    );
  }

  Future<void> startMusic() async {
    // أونلاين مفيش موسيقى نهائيًا، حتى لو الإعدادات مفتوحة
    // أو التطبيق رجع من الخلفية واحنا جوه غرفة.
    if (!musicOn || _inOnlineRoom || _musicPlaying) return;
    _musicPlaying = true;
    final wav = _cache.putIfAbsent('music_loop', synthMusicLoop);
    await _backend.startMusic(wav, musicVolume);
  }

  Future<void> stopMusic() async {
    if (!_musicPlaying) return;
    _musicPlaying = false;
    await _backend.stopMusic();
  }

  /// دخول/خروج غرفة أونلاين: الدخول يقفل الموسيقى فورًا
  /// (من اللوبي، أنضف من انتظار بدء الجيم والمكالمة)،
  /// والخروج يرجّعها لو إعداد الموسيقى مفتوح.
  void setInOnlineRoom(bool inRoom) {
    if (_inOnlineRoom == inRoom) return;
    _inOnlineRoom = inRoom;
    if (inRoom) {
      stopMusic();
    } else {
      startMusic();
    }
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
