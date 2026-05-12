import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

// Reused Paints and Paths to reduce allocations during painting
final Paint _applePaint = Paint()..style = PaintingStyle.fill..color = Colors.red;
final Paint _leafPaint = Paint()..style = PaintingStyle.fill..color = Colors.green;
final Paint _shaftPaint = Paint()..style = PaintingStyle.fill..color = Colors.brown;
final Paint _tipPaint = Paint()..style = PaintingStyle.fill..color = Colors.black;
final Path _reusedTipPath = Path();
final Path _reusedHeadPath = Path();

void main() {
  runApp(const MaterialApp(home: ArrowAppleGame()));
}

class ArrowAppleGame extends StatefulWidget {
  const ArrowAppleGame({super.key});

  @override
  State<ArrowAppleGame> createState() => _ArrowAppleGameState();
}

class _ArrowAppleGameState extends State<ArrowAppleGame>
    with TickerProviderStateMixin {
  late final AnimationController _rotationController;
  late final AnimationController _flightController;
  Timer? _timer;

  final List<double> _attachedLocalAngles = []; // radians relative to apple rotation
  bool _isFlying = false;
  bool _gameOver = false;
  bool _started = false;
  double? _flightTargetAngle;
  int _score = 0;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _rotationController =
        AnimationController(vsync: this, duration: const Duration(seconds: 6));
    _flightController =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  }

  void _startTimer() {
    _timer?.cancel();
    _seconds = 0;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_gameOver) setState(() => _seconds++);
    });
  }

  double _normalizeAngle(double a) {
    double v = a;
    while (v <= -pi) { v += 2 * pi; }
    while (v > pi) { v -= 2 * pi; }
    return v;
  }

  void _shootArrow() {
    if (_isFlying || _gameOver) return;
    if (!_started) {
      // start game on first tap: rotation and timer
      setState(() {
        _started = true;
      });
      _rotationController.repeat();
      _startTimer();
    }
    // predict apple rotation at arrow arrival so the flying arrow aims at that future surface point
    final rotationDuration = _rotationController.duration?.inMilliseconds ?? 6000;
    final flightDuration = _flightController.duration?.inMilliseconds ?? 600;
    final arrivalFraction = (_rotationController.value + (flightDuration / rotationDuration)) % 1.0;
    final predictedRotation = arrivalFraction * 2 * pi; // apple rotation at arrival
    // We only predict rotation for collision checks; flying arrow will travel straight up from shooter.
    _flightTargetAngle = null;

    setState(() => _isFlying = true);
    _flightController.reset();
    _flightController.forward().whenComplete(() {
      // use the predicted rotation at arrival for collision checks
      final double predicted = predictedRotation;
      // world impact angle: arrows travel from bottom to the apple's lower surface (world down)
      final double impactAngle = pi / 2;
      const double threshold = 0.12; // radians threshold for collision

      final collided = _attachedLocalAngles.any((local) {
        final abs = predicted + local; // absolute angle of existing stuck arrow at arrival
        double diff = (abs - impactAngle).abs();
        diff = diff > pi ? 2 * pi - diff : diff;
        return diff < threshold;
      });

      if (collided) {
        setState(() {
          _gameOver = true;
          _isFlying = false;
        });
        _timer?.cancel();
        _rotationController.stop();
        _flightController.stop();
      } else {
        // store the angle relative to the apple rotation at arrival
        final local = _normalizeAngle(impactAngle - predicted);
        setState(() {
          _attachedLocalAngles.add(local);
          _score++;
          _isFlying = false;
        });
      }
    });
  }

  void _restart() {
    setState(() {
      _attachedLocalAngles.clear();
      _gameOver = false;
      _started = false;
      _score = 0;
      _seconds = 0;
    });
    // ensure rotation stopped until first tap
    _rotationController.stop();
    _rotationController.reset();
    _flightController.stop();
    _flightController.reset();
    _timer?.cancel();
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _flightController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (_gameOver) {
            _restart();
          } else {
            _shootArrow();
          }
        },
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text('Score: $_score', style: const TextStyle(fontSize: 20)),
                    Text('Time: $_seconds s', style: const TextStyle(fontSize: 20)),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(builder: (context, constraints) {
                    final center = Offset(constraints.maxWidth / 2,
                      constraints.maxHeight / 2 - 40); // a bit up
                    // make the apple larger
                    final appleRadius = min(constraints.maxWidth, constraints.maxHeight) * 0.20;

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: _rotationController,
                        builder: (context, child) {
                          return AnimatedBuilder(
                            animation: _flightController,
                            builder: (context2, child2) {
                              return CustomPaint(
                                size: Size(constraints.maxWidth, constraints.maxHeight),
                                painter: _GamePainter(
                                  center: center,
                                  appleRadius: appleRadius,
                                  rotation: _rotationController.value * 2 * pi,
                                  attachedAngles: _attachedLocalAngles,
                                  isFlying: _isFlying,
                                  flightProgress: _flightController.value,
                                  flightTargetAngle: _flightTargetAngle,
                                ),
                              );
                            },
                          );
                        },
                      ),
                      if (!_started && !_gameOver)
                        const Center(
                            child: Text('Tap to play',
                                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold))),

                      if (_gameOver)
                        Center(
                            child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Game Over',
                                style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            Text('Score: $_score', style: const TextStyle(fontSize: 22)),
                            const SizedBox(height: 6),
                            Text('Time: $_seconds s', style: const TextStyle(fontSize: 22)),
                            const SizedBox(height: 12),
                            const Text('Tap to play again', style: TextStyle(fontSize: 16)),
                          ],
                        )),
                      // Ready arrow widget below the apple: child uses callback (lifting state up)
                      Positioned(
                        bottom: 24,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: ReadyArrow(onShoot: () {
                            // lifting state up: the child notifies parent to shoot
                            _shootArrow();
                          }),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReadyArrow extends StatelessWidget {
  final VoidCallback onShoot;
  const ReadyArrow({required this.onShoot, super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onShoot,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 50,
            color: Colors.brown,
          ),
          const SizedBox(height: 6),
          const Icon(Icons.arrow_upward, size: 28),
        ],
      ),
    );
  }
}

class _GamePainter extends CustomPainter {
  final Offset center;
  final double appleRadius;
  final double rotation;
  final List<double> attachedAngles;
  final bool isFlying;
  final double flightProgress;
  final double? flightTargetAngle;

  _GamePainter({
    required this.center,
    required this.appleRadius,
    required this.rotation,
    required this.attachedAngles,
    required this.isFlying,
    required this.flightProgress,
    required this.flightTargetAngle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Draw apple (red) in center and rotate a little visually
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.drawCircle(Offset.zero, appleRadius, _applePaint);
    // little leaf (drawn relative to apple)
    canvas.drawOval(
        Rect.fromLTWH(-appleRadius * 0.2, -appleRadius * 1.05, appleRadius * 0.6, appleRadius * 0.3),
        _leafPaint);
    canvas.restore();

    // Draw attached arrows (attachedAngles contains local offsets relative to apple rotation)
    for (final local in attachedAngles) {
      final double current = rotation + local;
      _drawStuckArrow(canvas, center, appleRadius, current);
    }

    // If currently flying, draw the flying arrow from bottom toward the top of the apple
    if (isFlying) {
      final start = Offset(size.width / 2, size.height - 80);
      // arrows travel straight up from shooter and hit the apple's lower surface (world down)
      final Offset end = center + Offset(0, appleRadius + 4);
      final pos = Offset.lerp(start, end, flightProgress) ?? end;
      _drawFlyingArrow(canvas, pos);
    }
  }

  void _drawFlyingArrow(Canvas canvas, Offset pos) {
    // shaft
    canvas.drawRect(Rect.fromCenter(center: pos, width: 6, height: 40), _shaftPaint);
    // arrow head (reuse path)
    _reusedTipPath.reset();
    _reusedTipPath.moveTo(pos.dx - 8, pos.dy - 22);
    _reusedTipPath.lineTo(pos.dx + 8, pos.dy - 22);
    _reusedTipPath.lineTo(pos.dx, pos.dy - 32);
    _reusedTipPath.close();
    canvas.drawPath(_reusedTipPath, _tipPaint);
  }

  void _drawStuckArrow(Canvas canvas, Offset center, double radius, double angle) {
    // position at apple border + small offset
    final double x = center.dx + (radius + 20) * cos(angle);
    final double y = center.dy + (radius + 20) * sin(angle);
    final Offset pos = Offset(x, y);
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(angle + pi / 2);
    // shaft (local coords)
    canvas.drawRect(Rect.fromCenter(center: Offset(0, 0), width: 6, height: 40), _shaftPaint);
    // head (reuse path in local coords)
    _reusedHeadPath.reset();
    _reusedHeadPath.moveTo(-8, -20);
    _reusedHeadPath.lineTo(8, -20);
    _reusedHeadPath.lineTo(0, -30);
    _reusedHeadPath.close();
    canvas.drawPath(_reusedHeadPath, _tipPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GamePainter oldDelegate) {
    return oldDelegate.rotation != rotation ||
        !listEquals(oldDelegate.attachedAngles, attachedAngles) ||
        oldDelegate.isFlying != isFlying ||
        oldDelegate.flightProgress != flightProgress;
  }
}
