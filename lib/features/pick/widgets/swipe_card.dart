import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexplay/core/app_colors.dart';

/// Card que pode ser arrastado para a direita (gostei) ou para a esquerda (pular).
///
/// Use uma `GlobalKey<SwipeCardState>` para disparar o gesto pelos botões.
class SwipeCard extends StatefulWidget {
  const SwipeCard({
    super.key,
    required this.child,
    required this.onSwipe,
    required this.likeLabel,
    this.skipLabel = 'Pular',
    this.progress,
    this.comingFrom,
  });

  final Widget child;

  /// O card está voltando para a tela: 1 entra pela direita e -1 pela esquerda.
  /// Nulo é um card novo, que já nasce no lugar.
  final int? comingFrom;

  /// Recebe o quanto o card já saiu do lugar, de 0 a 1, para quem está atrás
  /// acompanhar o gesto.
  final ValueNotifier<double>? progress;

  /// Chamado quando o card sai da tela. `liked` é true para a direita.
  final ValueChanged<bool> onSwipe;
  final String likeLabel;
  final String skipLabel;

  @override
  State<SwipeCard> createState() => SwipeCardState();
}

class SwipeCardState extends State<SwipeCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Animation<Offset>? _animation;
  Offset _offset = Offset.zero;
  double _width = 360;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 220),
        )..addListener(() {
          final animation = _animation;
          if (animation != null) _moveTo(animation.value);
        });
    _placeNewCard();
  }

  @override
  void didUpdateWidget(SwipeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Chegou outro card (chave diferente).
    if (widget.child.key != oldWidget.child.key) _placeNewCard();
  }

  void _placeNewCard() {
    _controller.stop();
    _animation = null;
    _leaving = false;
    final from = widget.comingFrom;
    _offset = from == null ? Offset.zero : Offset(from * _width * 1.4, 30);
    // Depois do frame: não dá para avisar outro widget no meio do build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (from == null || _reduceMotion) {
        _moveTo(Offset.zero);
      } else {
        _animateTo(Offset.zero);
      }
    });
  }

  void _moveTo(Offset offset) {
    setState(() => _offset = offset);
    widget.progress?.value = (offset.dx.abs() / (_width * 0.5)).clamp(0, 1);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Faz o card sair da tela, como se tivesse sido arrastado.
  Future<void> swipe(bool liked) async {
    if (_leaving) return;
    _leaving = true;
    if (!_reduceMotion) {
      final end = Offset((liked ? 1 : -1) * _width * 1.4, _offset.dy + 30);
      await _animateTo(end, curve: Curves.easeIn);
    }
    if (mounted) widget.onSwipe(liked);
  }

  Future<void> _animateTo(Offset target, {Curve curve = Curves.easeOut}) {
    _animation = Tween(
      begin: _offset,
      end: target,
    ).animate(CurvedAnimation(parent: _controller, curve: curve));
    return _controller.forward(from: 0);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_leaving) return;
    _moveTo(_offset + details.delta);
  }

  void _onPanEnd(DragEndDetails details) {
    if (_leaving) return;
    final velocity = details.velocity.pixelsPerSecond.dx;
    final threshold = _width * 0.28;
    if (_offset.dx > threshold || velocity > 900) {
      swipe(true);
    } else if (_offset.dx < -threshold || velocity < -900) {
      swipe(false);
    } else if (_reduceMotion) {
      _moveTo(Offset.zero);
    } else {
      _animateTo(Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = constraints.maxWidth;
        final progress = (_offset.dx / (_width * 0.28)).clamp(-1.0, 1.0);

        return Semantics(
          customSemanticsActions: {
            CustomSemanticsAction(label: widget.likeLabel): () => swipe(true),
            CustomSemanticsAction(label: widget.skipLabel): () => swipe(false),
          },
          child: GestureDetector(
            onPanUpdate: _onPanUpdate,
            onPanEnd: _onPanEnd,
            child: Transform.translate(
              offset: _offset,
              child: Transform.rotate(
                angle: _offset.dx / _width * 0.25,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.child,
                    if (progress > 0)
                      Positioned(
                        top: 28,
                        left: 24,
                        child: Opacity(
                          opacity: progress,
                          child: _Stamp(
                            label: widget.likeLabel,
                            color: AppColors.accent,
                            angle: -0.2,
                          ),
                        ),
                      ),
                    if (progress < 0)
                      Positioned(
                        top: 28,
                        right: 24,
                        child: Opacity(
                          opacity: -progress,
                          child: _Stamp(
                            label: widget.skipLabel,
                            color: AppColors.textSoft,
                            angle: 0.2,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.label, required this.color, required this.angle});

  final String label;
  final Color color;
  final double angle;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xB30F1014),
          border: Border.all(color: color, width: 2.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: color,
          ),
        ),
      ),
    );
  }
}
