import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/answer_normalizer.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../word_selection/pronunciation_player.dart';

/// Zıpla oyununda diğer platform için hedef kelimeyle aynı İngilizce veya aynı
/// Türkçe anlama sahip olmayan bir çeldirici kelime seçer.
@visibleForTesting
ContentWord pickZiplaDistractor({
  required ContentWord target,
  required List<ContentWord> pool,
  List<ContentWord> fallbackPool = const [],
  math.Random? random,
}) {
  final rng = random ?? math.Random();
  final targetEn = normalizeEnglishAnswer(target.en);
  final targetTr = normalizeTurkishText(target.tr);

  bool isDistinct(ContentWord candidate) {
    if (candidate.id == target.id) return false;
    if (normalizeEnglishAnswer(candidate.en) == targetEn) return false;
    if (normalizeTurkishText(candidate.tr) == targetTr) return false;
    return true;
  }

  final distinctInPool = pool.where(isDistinct).toList();
  if (distinctInPool.isNotEmpty) {
    return distinctInPool[rng.nextInt(distinctInPool.length)];
  }

  final distinctInFallback = fallbackPool.where(isDistinct).toList();
  if (distinctInFallback.isNotEmpty) {
    return distinctInFallback[rng.nextInt(distinctInFallback.length)];
  }

  // Tüm havuz aynı anlamlı kelimelerden oluşsa dahi aynı EN/TR gösterilmez.
  final altEn = targetEn == 'other' ? 'different' : 'other';
  final altTr = targetTr == 'diğer' ? 'farklı' : 'diğer';
  return ContentWord(
    id: '__zipla_fallback_${target.id}',
    en: altEn,
    tr: altTr,
    pos: target.pos,
    kategori: target.kategori,
    seviye: target.seviye,
    sesKelime: '',
  );
}

/// Zıpla Kelime 3D — `docs/Zıpla Kelime 3D.html` oyununun tam çevrimdışı,
/// izometrik 3B projeksiyonlu yerel Flutter uyarlaması.
///
/// İsteğe bağlıdır: puan vermez, FSRS'e girmez, tekrar zamanını değiştirmez.
class ZiplaKelimeGameScreen extends ConsumerStatefulWidget {
  const ZiplaKelimeGameScreen({
    super.key,
    required this.words,
    this.random,
  });

  final List<ContentWord> words;
  final math.Random? random;

  @override
  ConsumerState<ZiplaKelimeGameScreen> createState() =>
      _ZiplaKelimeGameScreenState();
}

enum _GameState { idle, charge, jump, fall, hit, won, over }

class _Platform {
  _Platform({
    required this.x,
    required this.z,
    required this.s,
    required this.color,
    required this.dirX,
    required this.dirZ,
    required this.round,
    this.label,
    this.ok = false,
    this.moveAmp = 0,
    this.moveSpeed = 0,
    this.movePhase = 0,
    double initialY = 0,
  })  : bx = x,
        bz = z,
        y = initialY;

  double x;
  double z;
  final double bx;
  final double bz;
  double y;
  final double s;
  final Color color;
  final double dirX;
  final double dirZ;
  final bool round;
  final String? label;
  final bool ok;
  final double moveAmp;
  final double moveSpeed;
  final double movePhase;
  double fallVel = 0;
}

class _Particle {
  _Particle({
    required this.x,
    required this.y,
    required this.z,
    required this.vx,
    required this.vy,
    required this.vz,
    required this.color,
  });

  double x, y, z, vx, vy, vz;
  final Color color;
  double life = 1.0;
}

class _FloatingText {
  _FloatingText({required this.text, required this.x, required this.z});

  final String text;
  final double x;
  final double z;
  double life = 1.0;
}

class _ZiplaKelimeGameScreenState extends ConsumerState<ZiplaKelimeGameScreen>
    with SingleTickerProviderStateMixin {
  static const double _maxHold = 1.6;
  static const double _speed = 3.0;
  static const List<Color> _palette = [
    Color(0xFF2DD4BF),
    Color(0xFFFF6B6B),
    Color(0xFFFFD166),
    Color(0xFF6C5CE7),
    Color(0xFF06D6A0),
    Color(0xFFEF476F),
    Color(0xFFF78C6B),
    Color(0xFF118AB2),
  ];

  late final math.Random _rng;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  late _Platform _current;
  List<_Platform> _opts = [];
  List<_Platform> _old = [];
  final List<_Particle> _particles = [];
  final List<_FloatingText> _floats = [];

  double _px = 0, _py = 0, _pz = 0;
  double _focusX = 0, _focusZ = 0;
  double _hold = 0;
  double _jumpT = 0, _jumpDur = 0.4, _jumpH = 1.0, _jumpDist = 0;
  double _jx0 = 0, _jz0 = 0, _jdirX = 1, _jdirZ = 0;
  double _vy = 0;
  double _hitT = 0;
  double _time = 0;
  int _side = 0;
  bool _muted = false;

  _GameState _state = _GameState.idle;
  int _lvl = 1;
  int _best = 1;
  int _bestScore = 0;
  int _score = 0;
  int _baseScore = 0;
  int _combo = 0;
  int _lives = 3;
  int _got = 0;
  bool _reverse = false;
  late ContentWord _qa;
  final List<ContentWord> _lvlMissed = [];
  final Map<String, int> _wordReinforceCounts = {};

  int get _targetPerWord => widget.words.length >= 4 ? 1 : 2;

  int _goalOf(int _) => math.max(1, widget.words.length * _targetPerWord);
  double _rnd(double a, double b) => a + _rng.nextDouble() * (b - a);

  @override
  void initState() {
    super.initState();
    _rng = widget.random ?? math.Random();
    _muted = !(ref.read(soundEnabledProvider).asData?.value ?? true);
    _qa = widget.words.first;
    _resetLevel();
    _ticker = createTicker(_onTick)..start();
    unawaited(_loadPersistedProgress());
  }

  Future<void> _loadPersistedProgress() async {
    try {
      final saved =
          await ref.read(settingsRepositoryProvider).getZiplaProgress();
      if (!mounted) return;
      final untouchedStart =
          _state == _GameState.idle && _got == 0 && _score == 0;
      setState(() {
        _best = math.max(_best, saved.bestLevel);
        _bestScore = math.max(_bestScore, saved.bestScore);
        if (untouchedStart && saved.level > 1) {
          _lvl = saved.level;
          _resetLevel();
        }
      });
    } catch (_) {
      // Yalıtılmış widget testlerinde veritabanı override edilmemiş olabilir.
    }
  }

  void _persistProgress({required int levelToSave}) {
    if (_score > _bestScore) {
      _bestScore = _score;
    }
    if (levelToSave > _best) {
      _best = levelToSave;
    }
    final lvl = levelToSave;
    final bestLvl = _best;
    final bestSc = _bestScore;
    try {
      final settings = ref.read(settingsRepositoryProvider);
      unawaited(
        settings.saveZiplaProgress(
          level: lvl,
          bestLevel: bestLvl,
          bestScore: bestSc,
        ),
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _resetLevel() {
    _old = [];
    _particles.clear();
    _floats.clear();
    _score = _baseScore;
    _lives = 3;
    _got = 0;
    _lvlMissed.clear();
    _wordReinforceCounts.clear();
    _combo = 0;
    _state = _GameState.idle;
    _hold = 0;
    _px = 0;
    _py = 0;
    _pz = 0;

    _current = _Platform(
      x: 0,
      z: 0,
      s: 1.0,
      color: _palette[0],
      dirX: 1,
      dirZ: 0,
      round: false,
    );
    _spawnPair();
    final m = _mid();
    _focusX = m.$1;
    _focusZ = m.$2;
  }

  void _spawnPair() {
    final pool = widget.words;
    final unreinforced = pool
        .where((w) => (_wordReinforceCounts[w.id] ?? 0) < _targetPerWord)
        .toList();
    final targetPool = unreinforced.isNotEmpty ? unreinforced : pool;
    final a = targetPool[_rng.nextInt(targetPool.length)];
    List<ContentWord> fallbackSystemWords = const [];
    try {
      fallbackSystemWords =
          ref.read(contentWordsProvider).asData?.value ?? const [];
    } catch (_) {}
    final b = pickZiplaDistractor(
      target: a,
      pool: pool,
      fallbackPool: fallbackSystemWords,
      random: _rng,
    );
    _qa = a;
    _reverse = _lvl >= 3 && _rng.nextDouble() < 0.35;
    final okIndex = _rng.nextBool() ? 0 : 1;

    _Platform makeOpt(double dx, double dz, int i) {
      final gap = _rnd(2.2, 2.6 + math.min(_lvl, 10) * 0.12);
      final size = _rnd(0.95, 1.15) * (1 - math.min(_lvl, 10) * 0.015);
      final moving = _lvl >= 4 &&
          _rng.nextDouble() < math.min(0.5, math.max(0, _lvl - 3) * 0.12);
      final word = i == okIndex ? a : b;
      return _Platform(
        x: _current.x + dx * gap,
        z: _current.z + dz * gap,
        s: size,
        color: _palette[_rng.nextInt(_palette.length)],
        dirX: dx,
        dirZ: dz,
        round: _rng.nextDouble() < 0.35,
        label: _reverse ? word.tr : word.en,
        ok: i == okIndex,
        moveAmp: moving ? 0.4 : 0,
        moveSpeed: moving ? _rnd(1.0, 1.6) : 0,
        movePhase: _rng.nextDouble() * 6.28,
        initialY: 4.5,
      );
    }

    _opts = [makeOpt(1, 0, 0), makeOpt(0, 1, 1)];
    final soundOn = ref.read(soundEnabledProvider).asData?.value ?? true;
    if (_reverse && !_muted && soundOn) {
      ref.read(pronunciationPlayerProvider).playWord(a);
    }
  }

  (double, double) _mid() {
    if (_opts.length < 2) return (_current.x, _current.z);
    return (
      (_current.x + _opts[0].bx + _opts[1].bx) / 3,
      (_current.z + _opts[0].bz + _opts[1].bz) / 3,
    );
  }

  bool _inside(_Platform p) {
    final dx = _px - p.x;
    final dz = _pz - p.z;
    return p.round
        ? math.sqrt(dx * dx + dz * dz) <= p.s
        : (dx.abs() <= p.s && dz.abs() <= p.s);
  }

  void _burst(double x, double z, Color color, int count) {
    for (var i = 0; i < count; i++) {
      final a = _rng.nextDouble() * 6.28;
      final spd = _rnd(1.0, 3.0);
      _particles.add(
        _Particle(
          x: x,
          y: 0.1,
          z: z,
          vx: math.cos(a) * spd,
          vy: _rnd(2.0, 4.8),
          vz: math.sin(a) * spd,
          color: color,
        ),
      );
    }
  }

  void _startJump() {
    _jumpDist = _hold * _speed;
    _jumpDur = 0.35 + _jumpDist * 0.06;
    _jumpH = 0.8 + _jumpDist * 0.25;
    _jumpT = 0;
    _jdirX = _opts[_side].dirX;
    _jdirZ = _opts[_side].dirZ;
    _jx0 = _px;
    _jz0 = _pz;
    _state = _GameState.jump;
  }

  void _land() {
    _Platform? hit;
    for (final o in _opts) {
      if (_inside(o)) {
        hit = o;
        break;
      }
    }

    if (hit != null && hit.ok) {
      final dist = math.sqrt(
        math.pow(_px - hit.x, 2) + math.pow(_pz - hit.z, 2),
      );
      final perfect = dist < 0.22;
      var gain = 1;
      if (perfect) {
        _combo++;
        gain = 2 * _combo;
      } else {
        _combo = 0;
      }
      _score += gain;
      _got++;
      _wordReinforceCounts[_qa.id] = (_wordReinforceCounts[_qa.id] ?? 0) + 1;
      final soundOn = ref.read(soundEnabledProvider).asData?.value ?? true;
      if (!_muted && soundOn) {
        ref.read(pronunciationPlayerProvider).playWord(_qa);
      }
      HapticFeedback.lightImpact();
      _burst(_px, _pz, hit.color, perfect ? 22 : 8);
      hit.y -= 0.15;
      _py = -0.15;

      _old.add(_current);
      for (final o in _opts) {
        if (o != hit) _old.add(o);
      }
      _current = hit;

      final star = perfect ? ' ★${_combo > 1 ? ' x$_combo' : ''}' : '';
      _floats.add(_FloatingText(text: '+$gain$star', x: _px, z: _pz));

      final allWordsReinforced = widget.words.every(
        (w) => (_wordReinforceCounts[w.id] ?? 0) >= _targetPerWord,
      );
      if (allWordsReinforced || _got >= _goalOf(_lvl)) {
        _state = _GameState.won;
        if (_lvl + 1 > _best) _best = _lvl + 1;
        _persistProgress(levelToSave: _lvl + 1);
        _burst(_px, _pz, const Color(0xFFFFD166), 30);
      } else {
        _spawnPair();
        _state = _GameState.idle;
      }
    } else if (hit != null) {
      _combo = 0;
      if (!_lvlMissed.any((w) => w.id == _qa.id)) _lvlMissed.add(_qa);
      HapticFeedback.mediumImpact();
      _floats.add(
        _FloatingText(text: '✗ ${_qa.tr} = ${_qa.en}', x: _px, z: _pz),
      );
      _state = _GameState.hit;
      _hitT = 1.0;
    } else if (_inside(_current)) {
      _combo = 0;
      _state = _GameState.idle;
    } else {
      _state = _GameState.fall;
      _vy = 0;
      HapticFeedback.mediumImpact();
    }
  }

  void _loseLife() {
    _lives--;
    if (_lives <= 0) {
      _state = _GameState.over;
      _persistProgress(levelToSave: _lvl);
    } else {
      _px = _current.x;
      _py = 0;
      _pz = _current.z;
      _state = _GameState.idle;
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastTick = elapsed;
    _time += dt;

    if (_state == _GameState.charge) {
      _hold = math.min(_hold + dt, _maxHold);
    } else if (_state == _GameState.jump) {
      _jumpT += dt / _jumpDur;
      final e = math.min(_jumpT, 1.0);
      _px = _jx0 + _jdirX * _jumpDist * e;
      _pz = _jz0 + _jdirZ * _jumpDist * e;
      _py = math.sin(math.pi * e) * _jumpH;
      if (_jumpT >= 1.0) {
        _py = 0;
        _land();
      }
    } else if (_state == _GameState.fall) {
      _vy -= 16 * dt;
      _py += _vy * dt;
      if (_py < -6.5) _loseLife();
    } else if (_state == _GameState.hit) {
      _hitT -= dt;
      if (_hitT <= 0) {
        _burst(_px, _pz, AppColors.wrong, 14);
        _loseLife();
      }
    }

    if ((_state == _GameState.idle || _state == _GameState.won) && _py < 0) {
      _py -= _py * math.min(1.0, dt * 6);
    }

    // Platform drop-in ve hareket
    for (final p in [_current, ..._opts]) {
      p.y += (0 - p.y) * math.min(1.0, dt * 6);
      if (p.moveAmp > 0 &&
          p != _current &&
          _state != _GameState.hit &&
          _state != _GameState.fall) {
        final offset = p.moveAmp * math.sin(_time * p.moveSpeed + p.movePhase);
        if (p.dirX != 0) {
          p.z = p.bz + offset;
        } else {
          p.x = p.bx + offset;
        }
      }
    }

    _old.removeWhere((p) {
      p.fallVel += dt * 18;
      p.y -= p.fallVel * dt;
      return p.y < -12;
    });

    for (var i = _particles.length - 1; i >= 0; i--) {
      final q = _particles[i];
      q.vy -= 14 * dt;
      q.x += q.vx * dt;
      q.y += q.vy * dt;
      q.z += q.vz * dt;
      q.life -= dt * 1.6;
      if (q.life <= 0) _particles.removeAt(i);
    }

    for (var i = _floats.length - 1; i >= 0; i--) {
      _floats[i].life -= dt * 0.85;
      if (_floats[i].life <= 0) _floats.removeAt(i);
    }

    final m = _mid();
    final k = math.min(1.0, dt * 4);
    _focusX += (m.$1 - _focusX) * k;
    _focusZ += (m.$2 - _focusZ) * k;

    setState(() {});
  }

  void _onPointerDown(PointerDownEvent e, double width) {
    // Oyun kelimeler pekişince veya can bitince sonsuz devam etmez;
    // ekrandaki "Devam et" ya da "Bitir" düğmesiyle seçim yapılır.
    if (_state == _GameState.won || _state == _GameState.over) {
      return;
    }
    if (_state == _GameState.idle) {
      _side = e.localPosition.dx > width / 2 ? 1 : 0;
      _state = _GameState.charge;
      _hold = 0;
    }
  }

  void _handleContinuePlaying() {
    setState(() {
      if (_state == _GameState.won) {
        _lvl++;
        _baseScore = _score;
      }
      _persistProgress(levelToSave: _lvl);
      _resetLevel();
    });
  }

  void _onPointerUp() {
    if (_state == _GameState.charge) {
      _startJump();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final goal = _goalOf(_lvl);
    final progress = (_got / goal).clamp(0.0, 1.0);

    return Scaffold(
      key: const Key('screen_zipla_kelime'),
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            fit: StackFit.expand,
            children: [
              Listener(
                onPointerDown: (e) => _onPointerDown(e, constraints.maxWidth),
                onPointerUp: (_) => _onPointerUp(),
                onPointerCancel: (_) => _onPointerUp(),
                child: CustomPaint(
                  painter: _ZiplaIsoPainter(
                    current: _current,
                    opts: _opts,
                    old: _old,
                    particles: _particles,
                    floats: _floats,
                    px: _px,
                    py: _py,
                    pz: _pz,
                    focusX: _focusX,
                    focusZ: _focusZ,
                    state: _state,
                    holdRatio: _hold / _maxHold,
                    selectedSide: _side,
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconButton(
                            key: const Key('zipla_close_button'),
                            onPressed: () => Navigator.of(context).pop(),
                            icon: Icon(
                              Icons.close,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  l10n.ziplaLevelHeader(
                                    _lvl,
                                    '${'❤' * _lives}${'♡' * (3 - _lives)}',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '$_score',
                                  key: const Key('zipla_score'),
                                  style: const TextStyle(
                                    fontSize: 40,
                                    fontWeight: FontWeight.w800,
                                    height: 1.05,
                                  ),
                                ),
                                Text(
                                  l10n.ziplaBestLevel(_best),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => setState(() => _muted = !_muted),
                            icon: Icon(
                              _muted ? Icons.volume_off : Icons.volume_up,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: 200,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 6,
                            backgroundColor: AppColors.card,
                            color: AppColors.reviewAccent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: 140,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _state == _GameState.charge
                                ? (_hold / _maxHold).clamp(0.0, 1.0)
                                : 0,
                            minHeight: 7,
                            backgroundColor: AppColors.card,
                            color: AppColors.accent,
                          ),
                        ),
                      ),
                      const Spacer(),
                      IgnorePointer(
                        child: Column(
                          children: [
                            Text(
                              _reverse ? _qa.en : _qa.tr,
                              key: const Key('zipla_question_word'),
                              style: const TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              _reverse
                                  ? l10n.exerciseWhichTurkish
                                  : l10n.exerciseWhichEnglish,
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (_lvl == 1 && _got == 0) ...[
                              const SizedBox(height: 10),
                              Text(
                                l10n.ziplaHoldInstruction,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_state == _GameState.won || _state == _GameState.over)
                Container(
                  key: const Key('zipla_completion_dialog'),
                  color: AppColors.background.withValues(alpha: 0.90),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _state == _GameState.won
                              ? l10n.gameReinforcedTitle
                              : l10n.ziplaOutOfLives,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _state == _GameState.won
                              ? l10n.gameReinforcedBody(widget.words.length)
                              : l10n.ziplaLevelProgress(_lvl, _got, goal),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15.5,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          l10n.ziplaStarsScore(
                            '${'★' * _lives.clamp(0, 3)}${'☆' * (3 - _lives.clamp(0, 3))}',
                            _score,
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accentLight,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _lvlMissed.isEmpty
                              ? l10n.ziplaNoMistakes
                              : l10n.ziplaReviewMissed(
                                  _lvlMissed
                                      .map((w) => '${w.en} = ${w.tr}')
                                      .join(' · '),
                                ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 52,
                                child: OutlinedButton(
                                  key: const Key('zipla_continue_button'),
                                  onPressed: _handleContinuePlaying,
                                  child: Text(l10n.gameContinueButton),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: SizedBox(
                                height: 52,
                                child: FilledButton(
                                  key: const Key('zipla_finish_button'),
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: Text(l10n.gameFinishButton),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ZiplaIsoPainter extends CustomPainter {
  _ZiplaIsoPainter({
    required this.current,
    required this.opts,
    required this.old,
    required this.particles,
    required this.floats,
    required this.px,
    required this.py,
    required this.pz,
    required this.focusX,
    required this.focusZ,
    required this.state,
    required this.holdRatio,
    required this.selectedSide,
  });

  final _Platform current;
  final List<_Platform> opts;
  final List<_Platform> old;
  final List<_Particle> particles;
  final List<_FloatingText> floats;
  final double px, py, pz;
  final double focusX, focusZ;
  final _GameState state;
  final double holdRatio;
  final int selectedSide;

  Offset _project(double x, double y, double z, Size size) {
    final scale = math.min(size.width, size.height) * 0.088;
    final rx = x - focusX;
    final rz = z - focusZ;
    // İzometrik kamera: sol yön (+x) sol-yukarı, sağ yön (+z) sağ-yukarı
    final sx = size.width * 0.5 + (rz - rx) * scale * 0.88;
    final sy = size.height * 0.54 - (rx + rz) * scale * 0.46 - y * scale;
    return Offset(sx, sy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Sırala: arkadan öne (depth = x + z büyük olan arkada)
    final allPlatforms = [...old, current, ...opts]
      ..sort((a, b) => (b.x + b.z).compareTo(a.x + a.z));

    for (var i = 0; i < allPlatforms.length; i++) {
      final p = allPlatforms[i];
      final highlight = state == _GameState.charge &&
          opts.length > selectedSide &&
          opts[selectedSide] == p;
      _drawPlatform(canvas, size, p, highlight: highlight);
    }

    // Oyuncu
    _drawPlayer(canvas, size);

    // Parçacıklar
    for (final q in particles) {
      final o = _project(q.x, q.y, q.z, size);
      canvas.drawCircle(
        o,
        (4.5 * q.life).clamp(1.0, 5.0),
        Paint()..color = q.color.withValues(alpha: q.life.clamp(0.0, 1.0)),
      );
    }

    // Uçuşan skor/geri bildirim metinleri
    for (final f in floats) {
      final o = _project(f.x, 1.5 + (1 - f.life) * 1.2, f.z, size);
      final tp = TextPainter(
        text: TextSpan(
          text: f.text,
          style: TextStyle(
            color: AppColors.textPrimary
                .withValues(alpha: f.life.clamp(0.0, 1.0)),
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _drawPlatform(
    Canvas canvas,
    Size size,
    _Platform p, {
    required bool highlight,
  }) {
    final s = p.s;
    final h = 0.8;
    final top = [
      _project(p.x - s, p.y, p.z - s, size),
      _project(p.x + s, p.y, p.z - s, size),
      _project(p.x + s, p.y, p.z + s, size),
      _project(p.x - s, p.y, p.z + s, size),
    ];
    final bot = [
      _project(p.x - s, p.y - h, p.z - s, size),
      _project(p.x + s, p.y - h, p.z - s, size),
      _project(p.x + s, p.y - h, p.z + s, size),
      _project(p.x - s, p.y - h, p.z + s, size),
    ];

    final baseColor = highlight
        ? Color.lerp(p.color, Colors.white, 0.28)!
        : p.color;
    final leftColor = Color.lerp(baseColor, Colors.black, 0.25)!;
    final rightColor = Color.lerp(baseColor, Colors.black, 0.42)!;

    // Sol-ön yüz (0-1)
    final leftFace = Path()
      ..moveTo(top[0].dx, top[0].dy)
      ..lineTo(top[1].dx, top[1].dy)
      ..lineTo(bot[1].dx, bot[1].dy)
      ..lineTo(bot[0].dx, bot[0].dy)
      ..close();
    canvas.drawPath(leftFace, Paint()..color = leftColor);

    // Sağ-ön yüz (0-3)
    final rightFace = Path()
      ..moveTo(top[0].dx, top[0].dy)
      ..lineTo(top[3].dx, top[3].dy)
      ..lineTo(bot[3].dx, bot[3].dy)
      ..lineTo(bot[0].dx, bot[0].dy)
      ..close();
    canvas.drawPath(rightFace, Paint()..color = rightColor);

    // Üst yüz
    final topFace = Path()
      ..moveTo(top[0].dx, top[0].dy)
      ..lineTo(top[1].dx, top[1].dy)
      ..lineTo(top[2].dx, top[2].dy)
      ..lineTo(top[3].dx, top[3].dy)
      ..close();
    canvas.drawPath(topFace, Paint()..color = baseColor);

    if (p.label != null) {
      final center = _project(p.x, p.y, p.z, size);
      final tp = TextPainter(
        text: TextSpan(
          text: p.label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 110);
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _drawPlayer(Canvas canvas, Size size) {
    final squash = state == _GameState.charge ? (1.0 - 0.35 * holdRatio) : 1.0;
    final widen = 1.0 + (1.0 - squash) * 0.45;
    final foot = _project(px, py, pz, size);
    final shadow = _project(px, 0.02, pz, size);

    // Gölge
    canvas.drawOval(
      Rect.fromCenter(center: shadow, width: 24, height: 12),
      Paint()..color = Colors.black.withValues(alpha: 0.3),
    );

    final bodyH = 32.0 * squash;
    final bodyW = 18.0 * widen;

    // Gövde
    final bodyPath = Path()
      ..moveTo(foot.dx - bodyW / 2, foot.dy)
      ..lineTo(foot.dx - bodyW * 0.25, foot.dy - bodyH)
      ..lineTo(foot.dx + bodyW * 0.25, foot.dy - bodyH)
      ..lineTo(foot.dx + bodyW / 2, foot.dy)
      ..close();
    canvas.drawPath(bodyPath, Paint()..color = const Color(0xFF1F2438));

    // Kafa
    canvas.drawCircle(
      Offset(foot.dx, foot.dy - bodyH - 8),
      9.5,
      Paint()..color = AppColors.accentLight,
    );
  }

  @override
  bool shouldRepaint(covariant _ZiplaIsoPainter oldDelegate) => true;
}
