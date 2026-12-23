import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Near-black canvas with the warm accent glow in the top-right corner, like
/// the desktop app's animated background.
class AudiraBackground extends StatelessWidget {
  const AudiraBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final glow = theme.colorScheme.primary;
    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (dark)
            IgnorePointer(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final h = constraints.maxHeight;
                  final side = w * 1.25;
                  return Stack(
                    children: [
                      Positioned(
                        top: -side * 0.48,
                        right: -side * 0.42,
                        width: side,
                        height: side,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                glow.withValues(alpha: 0.42),
                                glow.withValues(alpha: 0.20),
                                glow.withValues(alpha: 0.06),
                                glow.withValues(alpha: 0.0),
                              ],
                              stops: const [0.0, 0.30, 0.62, 1.0],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: h * 0.22,
                        right: -w * 0.35,
                        width: w * 0.95,
                        height: w * 0.95,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                glow.withValues(alpha: 0.09),
                                glow.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          child,
        ],
      ),
    );
  }
}

enum AudiraPillStyle { light, dark, ghost }

/// Desktop Audira's pill button: white for the main action, dark gray for
/// secondary actions, all with fully rounded ends and crisp pressed feedback.
class AudiraPillButton extends StatelessWidget {
  const AudiraPillButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.busy = false,
    this.style = AudiraPillStyle.light,
    this.dense = false,
    this.expand = false,
    this.tooltip,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;
  final AudiraPillStyle style;
  final bool dense;
  final bool expand;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final (bg, fg) = switch (style) {
      AudiraPillStyle.light => (
        dark ? Colors.white : const Color(0xFF17151B),
        dark ? const Color(0xFF0C0A0E) : Colors.white,
      ),
      AudiraPillStyle.dark => (
        dark ? const Color(0xFF2C2831) : const Color(0xFFE7E2EC),
        theme.colorScheme.onSurface,
      ),
      AudiraPillStyle.ghost => (
        Colors.transparent,
        theme.colorScheme.onSurfaceVariant,
      ),
    };
    final enabled = onPressed != null && !busy;
    final height = dense ? 38.0 : 44.0;
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        else if (icon != null)
          Icon(icon, size: dense ? 17 : 18, color: fg),
        if (busy || icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              fontFamily: 'Inter',
              fontSize: dense ? 13 : 14,
              fontWeight: style == AudiraPillStyle.light
                  ? FontWeight.w700
                  : FontWeight.w600,
              letterSpacing: -0.1,
            ),
          ),
        ),
      ],
    );
    final button = Opacity(
      opacity: enabled || busy ? 1 : 0.45,
      child: Material(
        color: bg,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          child: SizedBox(
            height: height,
            width: expand ? double.infinity : null,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: dense ? 14 : 18),
              child: content,
            ),
          ),
        ),
      ),
    );
    final sized = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
      child: Align(
        widthFactor: expand ? 1 : null,
        heightFactor: 1,
        child: button,
      ),
    );
    if (tooltip == null) {
      return Semantics(button: true, label: label, child: sized);
    }
    return Tooltip(
      message: tooltip!,
      child: Semantics(button: true, label: label, child: sized),
    );
  }
}

/// The white circular play/pause control from the desktop player bar.
class AudiraCirclePlayButton extends StatelessWidget {
  const AudiraCirclePlayButton({
    super.key,
    required this.playing,
    required this.onPressed,
    this.busy = false,
    this.size = 44,
    this.tooltip,
  });

  final bool playing;
  final VoidCallback? onPressed;
  final bool busy;
  final double size;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? const Color(0xFFFFFFFF) : const Color(0xFF17151B);
    final fg = dark ? const Color(0xFF0C0A0E) : const Color(0xFFFFFFFF);
    final button = Material(
      color: onPressed == null ? bg.withValues(alpha: 0.4) : bg,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: busy ? null : onPressed,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: busy
                ? SizedBox(
                    width: size * 0.42,
                    height: size * 0.42,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: fg,
                    ),
                  )
                : Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: fg,
                    size: size * 0.62,
                  ),
          ),
        ),
      ),
    );
    final withTooltip = tooltip == null
        ? button
        : Tooltip(message: tooltip!, child: button);
    return Semantics(
      button: true,
      label: tooltip ?? (playing ? 'Pause' : 'Play'),
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: 44, minHeight: 44),
        child: Center(widthFactor: 1, heightFactor: 1, child: withTooltip),
      ),
    );
  }
}

/// Header used by Account, Settings and other pushed pages: optional back
/// chevron beside a bold title, and a close button at the right.
class AudiraPageHeader extends StatelessWidget {
  const AudiraPageHeader({
    super.key,
    required this.title,
    this.showBack = false,
    this.showClose = true,
    this.onBack,
    this.onClose,
    this.trailing,
  });

  final String title;
  final bool showBack;
  final bool showClose;
  final VoidCallback? onBack;
  final VoidCallback? onClose;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      height: 60,
      child: Padding(
        padding: EdgeInsets.only(left: showBack ? 4 : 20, right: 8),
        child: Row(
          children: [
            if (showBack)
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, size: 28),
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                tooltip: 'Back',
              ),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: text,
                  fontFamily: 'Inter',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
            ),
            ?trailing,
            if (showClose)
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 24),
                onPressed: onClose ?? () => Navigator.of(context).maybePop(),
                tooltip: 'Close',
              ),
          ],
        ),
      ),
    );
  }
}

/// Round translucent back button that floats over a collection or artist
/// header image.
class AudiraCircleBackButton extends StatelessWidget {
  const AudiraCircleBackButton({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: 'Back',
      child: Material(
        color: dark ? const Color(0x73000000) : const Color(0x1F000000),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap ?? () => Navigator.of(context).maybePop(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              Icons.arrow_back_rounded,
              size: 22,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

/// Small gray group heading over groups of settings rows.
class AudiraGroupLabel extends StatelessWidget {
  const AudiraGroupLabel(
    this.text, {
    super.key,
    this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 6),
  });

  final String text;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Text(
        text,
        style: TextStyle(
          color: Theme.of(
            context,
          ).colorScheme.onSurfaceVariant.withValues(alpha: 0.82),
          fontFamily: 'Inter',
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Desktop-style rounded chip used for mood filters and search filters: a
/// translucent white fill, heavier when selected, with a 44dp touch target.
class AudiraChip extends StatelessWidget {
  const AudiraChip({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = selected
        ? (dark ? const Color(0x2EFFFFFF) : const Color(0x24000000))
        : (dark ? const Color(0x12FFFFFF) : const Color(0x0D000000));
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(11),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: TextStyle(
                    color: scheme.onSurface.withValues(
                      alpha: selected ? 1 : 0.94,
                    ),
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The small red "E" badge explicit tracks carry beside their title.
class ExplicitBadge extends StatelessWidget {
  const ExplicitBadge({super.key, this.size = 13});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AudiraColors.darkAccent,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        'E',
        style: TextStyle(
          color: Colors.white,
          fontFamily: 'Inter',
          fontSize: size * 0.68,
          fontWeight: FontWeight.w800,
          height: 1.0,
        ),
      ),
    );
  }
}

/// Hairline divider that inset content uses.
class AudiraDivider extends StatelessWidget {
  const AudiraDivider({
    super.key,
    this.indent = 0,
    this.endIndent = 0,
    this.vertical = 16,
  });

  final double indent;
  final double endIndent;
  final double vertical;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: vertical),
      child: Divider(
        height: 1,
        thickness: 1,
        indent: indent,
        endIndent: endIndent,
        color: dark ? const Color(0x14FFFFFF) : const Color(0x14000000),
      ),
    );
  }
}

/// A square rounded icon container, matching the account button and app-icon
/// tiles in the desktop chrome.
class AudiraIconBox extends StatelessWidget {
  const AudiraIconBox({
    super.key,
    required this.icon,
    this.size = 36,
    this.iconSize = 20,
    this.background,
    this.foreground,
    this.radius = 11,
    this.highlighted = false,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final Color? background;
  final Color? foreground;
  final double radius;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? const Color(0x0FFFFFFF),
        borderRadius: BorderRadius.circular(radius),
        border: highlighted
            ? Border.all(
                color: scheme.primary.withValues(alpha: 0.55),
                width: 1,
              )
            : null,
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: iconSize, color: foreground ?? scheme.primary),
    );
  }
}
