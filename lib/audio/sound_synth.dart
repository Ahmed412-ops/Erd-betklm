import 'dart:math';
import 'dart:typed_data';

/// توليف صوتي برمجي بالكامل: موسيقى ومؤثرات اللعبة بتتولد
/// كنغمات وإيقاع (مقام حجاز خفيف + دربكة) وقت التشغيل،
/// من غير أي ملفات صوت خارجية أو محمية الحقوق.
enum GameSound {
  button,
  letter,
  closeCountry,
  quarter,
  challenge,
  challengeWin,
  challengeFail,
  timeout,
  fullMonkey,
  trap,
  win,
  join,
  ready,
  coinFlip,
}

const int synthSampleRate = 22050;

// مقام حجاز على ري: ري، مي بيمول، فا دييز، صول، لا، سي بيمول، دو.
const double _d4 = 293.66;
const double _eb4 = 311.13;
const double _fs4 = 369.99;
const double _g4 = 392.00;
const double _a4 = 440.00;
const double _bb4 = 466.16;
const double _c5 = 523.25;
const double _d5 = 587.33;
const double _eb5 = 622.25;
const double _fs5 = 739.99;
const double _a5 = 880.00;
const double _d6 = 1174.66;

const List<double> _hijazLadder = [
  _d4,
  _eb4,
  _fs4,
  _g4,
  _a4,
  _bb4,
  _c5,
  _d5,
  _eb5,
  _fs5,
  _a5,
  _d6,
];

class _Track {
  _Track(double seconds)
    : samples = Float64List((seconds * synthSampleRate).round());

  final Float64List samples;
  final Random _noise = Random(42);

  void _add(int index, double value) {
    if (index >= 0 && index < samples.length) samples[index] += value;
  }

  /// نغمة وترية (عود/قانون): توافقيات بتخفت بسرعة.
  void pluck(double freq, double start, double dur, double amp) {
    final from = (start * synthSampleRate).round();
    final count = (dur * synthSampleRate).round();
    for (var i = 0; i < count; i++) {
      final t = i / synthSampleRate;
      final env = exp(-4.5 * t / dur) * (1 - exp(-90 * t));
      final v =
          sin(2 * pi * freq * t) +
          0.45 * sin(2 * pi * freq * 2 * t) +
          0.18 * sin(2 * pi * freq * 3 * t);
      _add(from + i, amp * env * v / 1.63);
    }
  }

  /// نغمة ناعمة (باص/تنبيه).
  void tone(double freq, double start, double dur, double amp) {
    final from = (start * synthSampleRate).round();
    final count = (dur * synthSampleRate).round();
    for (var i = 0; i < count; i++) {
      final t = i / synthSampleRate;
      final env = min(1.0, t * 40) * exp(-2.2 * t / dur);
      _add(
        from + i,
        amp * env * (sin(2 * pi * freq * t) + 0.25 * sin(4 * pi * freq * t)),
      );
    }
  }

  /// انزلاق ترددي (صفارة/صوت قرد).
  void sweep(
    double fromFreq,
    double toFreq,
    double start,
    double dur,
    double amp,
  ) {
    final from = (start * synthSampleRate).round();
    final count = (dur * synthSampleRate).round();
    var phase = 0.0;
    for (var i = 0; i < count; i++) {
      final frac = i / count;
      final freq = fromFreq + (toFreq - fromFreq) * frac;
      phase += 2 * pi * freq / synthSampleRate;
      final env = sin(pi * frac);
      _add(from + i, amp * env * (sin(phase) + 0.3 * sin(2 * phase)));
    }
  }

  /// «دم» الدربكة: ضربة واطية.
  void dum(double start, double amp) {
    final from = (start * synthSampleRate).round();
    final count = (0.22 * synthSampleRate).round();
    var phase = 0.0;
    for (var i = 0; i < count; i++) {
      final t = i / synthSampleRate;
      final freq = 130 - 55 * min(1.0, t / 0.12);
      phase += 2 * pi * freq / synthSampleRate;
      _add(from + i, amp * exp(-16 * t) * sin(phase));
    }
  }

  /// «تك» الدربكة / شيكر: ضوضاء قصيرة حادة.
  void tek(double start, double amp, {double dur = 0.05}) {
    final from = (start * synthSampleRate).round();
    final count = (dur * synthSampleRate).round();
    var prev = 0.0;
    for (var i = 0; i < count; i++) {
      final t = i / synthSampleRate;
      final white = _noise.nextDouble() * 2 - 1;
      final high = white - prev; // ترشيح بسيط يبرز الحدة
      prev = white;
      _add(from + i, amp * exp(-55 * t) * high * 0.6);
    }
  }

  Uint8List toWav() {
    final data = ByteData(44 + samples.length * 2);
    void ascii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        data.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    data.setUint32(4, 36 + samples.length * 2, Endian.little);
    ascii(8, 'WAVEfmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little); // PCM
    data.setUint16(22, 1, Endian.little); // mono
    data.setUint32(24, synthSampleRate, Endian.little);
    data.setUint32(28, synthSampleRate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    data.setUint32(40, samples.length * 2, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      final v = samples[i].clamp(-1.0, 1.0);
      data.setInt16(44 + i * 2, (v * 32767).round(), Endian.little);
    }
    return data.buffer.asUint8List();
  }
}

/// موسيقى خلفية مرحة بتلف: لحن حجاز على عود، باص، ودربكة وحدة.
/// 4 موازير × ثانيتين = لوب 8 ثواني بمستوى واطي.
Uint8List synthMusicLoop() {
  const bar = 2.0;
  final track = _Track(bar * 4);
  // لحن كل مازورة 8 نغمات (كروشات)، صفر = سكوت.
  const melody = <List<double>>[
    [_d5, 0, _eb5, _fs5, _a5, _fs5, _eb5, _d5],
    [_c5, 0, _bb4, _a4, _g4, _a4, _bb4, 0],
    [_d5, 0, _eb5, _fs5, _g4 * 2, _fs5, _eb5, _d5],
    [_a4, _bb4, _c5, _bb4, _a4, 0, _fs4, _eb4],
  ];
  const bassRoots = [_d4 / 2, _g4 / 2, _d4 / 2, _a4 / 2];
  for (var b = 0; b < 4; b++) {
    final t0 = b * bar;
    for (var i = 0; i < 8; i++) {
      final note = melody[b][i];
      if (note > 0) track.pluck(note, t0 + i * 0.25, 0.42, 0.20);
      // زخرفة خفيفة تحت اللحن في آخر كل مازورة.
      if (i == 6) track.pluck(_a4, t0 + i * 0.25 + 0.125, 0.25, 0.07);
    }
    track.tone(bassRoots[b], t0, 0.9, 0.16);
    track.tone(bassRoots[b] * 1.5, t0 + 1.0, 0.9, 0.12);
    // إيقاع وحدة: دم تك تك دم تك
    track.dum(t0, 0.50);
    track.tek(t0 + 0.5, 0.20);
    track.tek(t0 + 0.75, 0.14);
    track.dum(t0 + 1.0, 0.42);
    track.tek(t0 + 1.5, 0.20);
    track.tek(t0 + 1.75, 0.12, dur: 0.09);
  }
  return track.toWav();
}

/// مؤثر حدث واحد. [variant] بيحرّك درجة صوت الحرف مع طول الكلمة.
Uint8List synthSound(GameSound sound, {int variant = 0}) {
  final track = switch (sound) {
    GameSound.button => _Track(0.12)..pluck(_a5, 0, 0.11, 0.35),
    GameSound.letter =>
      _Track(0.22)..pluck(
        _hijazLadder[variant.clamp(0, _hijazLadder.length - 1)],
        0,
        0.2,
        0.42,
      ),
    GameSound.closeCountry =>
      _Track(0.75)
        ..dum(0, 0.55)
        ..pluck(_d5, 0, 0.3, 0.4)
        ..pluck(_fs5, 0.11, 0.3, 0.4)
        ..pluck(_a5, 0.22, 0.35, 0.42)
        ..pluck(_d6, 0.33, 0.4, 0.45)
        ..tek(0.33, 0.18),
    GameSound.quarter =>
      _Track(0.55)
        ..sweep(620, 300, 0, 0.28, 0.32)
        ..sweep(520, 240, 0.24, 0.3, 0.3)
        ..dum(0, 0.3),
    GameSound.challenge =>
      _Track(0.6)
        ..dum(0, 0.6)
        ..dum(0.16, 0.5)
        ..tone(_eb4, 0, 0.5, 0.28)
        ..tone(_fs4, 0, 0.5, 0.28)
        ..tek(0.32, 0.22),
    GameSound.challengeWin =>
      _Track(0.65)
        ..pluck(_a4, 0, 0.3, 0.4)
        ..pluck(_c5, 0.12, 0.3, 0.4)
        ..pluck(_d5, 0.24, 0.4, 0.44)
        ..dum(0.24, 0.4),
    GameSound.challengeFail =>
      _Track(0.65)
        ..pluck(_d5, 0, 0.3, 0.4)
        ..pluck(_bb4, 0.14, 0.3, 0.38)
        ..pluck(_eb4, 0.28, 0.38, 0.4)
        ..dum(0.28, 0.45),
    GameSound.timeout =>
      _Track(0.7)
        ..tone(880, 0, 0.16, 0.3)
        ..tone(880, 0.2, 0.16, 0.3)
        ..dum(0.42, 0.55)
        ..sweep(500, 220, 0.42, 0.26, 0.26),
    GameSound.fullMonkey => _monkeyChatter(),
    GameSound.trap =>
      _Track(0.85)
        ..sweep(500, 1500, 0, 0.3, 0.3)
        ..pluck(_d5, 0.28, 0.3, 0.4)
        ..pluck(_fs5, 0.4, 0.3, 0.4)
        ..pluck(_a5, 0.52, 0.38, 0.44)
        ..dum(0.52, 0.45),
    GameSound.win => _winFanfare(),
    GameSound.join =>
      _Track(0.35)
        ..pluck(_g4, 0, 0.2, 0.38)
        ..pluck(_d5, 0.12, 0.25, 0.4),
    GameSound.ready =>
      _Track(0.4)
        ..tone(_a5, 0, 0.35, 0.26)
        ..tone(_d6, 0.02, 0.35, 0.18),
    // رمية عملة شاشة كاملة: رنين معدني مع كل نص لفة بيبطأ
    // مع اللف، و«دينج» واضح لما العملة تقع وتستقر (~3.2 ث).
    GameSound.coinFlip =>
      _Track(3.7)
        ..pluck(_d6, 0, 0.25, 0.32)
        ..pluck(_a5, 0.10, 0.22, 0.30)
        ..pluck(_d6, 0.22, 0.22, 0.30)
        ..pluck(_a5, 0.36, 0.20, 0.28)
        ..pluck(_d6, 0.52, 0.20, 0.27)
        ..pluck(_a5, 0.70, 0.18, 0.25)
        ..pluck(_d6, 0.92, 0.20, 0.25)
        ..pluck(_a5, 1.18, 0.18, 0.23)
        ..pluck(_d6, 1.50, 0.20, 0.23)
        ..pluck(_a5, 1.90, 0.18, 0.21)
        ..pluck(_d6, 2.38, 0.22, 0.21)
        ..pluck(_a5, 2.82, 0.20, 0.19)
        ..tone(_d6, 3.20, 0.45, 0.34)
        ..tone(_a5, 3.22, 0.40, 0.20)
        ..tek(3.20, 0.22)
        ..dum(3.20, 0.35),
  };
  return track.toWav();
}

_Track _monkeyChatter() {
  final track = _Track(0.9);
  for (var i = 0; i < 4; i++) {
    track.sweep(950 + i * 90, 1500 + i * 60, i * 0.16, 0.13, 0.30);
  }
  track.sweep(800, 350, 0.66, 0.24, 0.3);
  track.dum(0.66, 0.4);
  return track;
}

_Track _winFanfare() {
  final track = _Track(1.5);
  const notes = [_d5, _fs5, _a5, _d6, _a5, _d6];
  for (var i = 0; i < notes.length; i++) {
    track.pluck(notes[i], i * 0.16, 0.5, 0.42);
  }
  track.dum(0, 0.55);
  track.dum(0.48, 0.5);
  track.dum(0.8, 0.6);
  for (var i = 0; i < 6; i++) {
    track.tek(0.85 + i * 0.07, 0.16);
  }
  track.pluck(_d5, 1.0, 0.5, 0.35);
  track.pluck(_fs5, 1.0, 0.5, 0.3);
  track.pluck(_a5, 1.0, 0.5, 0.3);
  return track;
}
