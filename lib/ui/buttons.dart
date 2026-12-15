import 'package:flutter/material.dart';
import 'art.dart';
import 'theme.dart';

class PetButton extends StatelessWidget {
  const PetButton(
    this.label,
    this.onTap, {
    super.key,
    this.icon,
    this.color = lavender,
    this.radius = 12,
    this.shadow = const Offset(3, 4),
    this.fontSize = 16,
    this.vertical = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.tooltip,
    this.foreground = ink,
    this.gap = 9,
    this.iconSize = 21,
  });
  final String label;
  final VoidCallback onTap;
  final Glyph? icon;
  final Color? color;
  final Color foreground;
  final double radius, fontSize, gap, iconSize;
  final Offset shadow;
  final bool vertical;
  final EdgeInsets padding;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final children = <Widget>[
      if (icon != null) Mark(icon!, color: foreground, size: iconSize),
      if (icon != null && label.isNotEmpty) SizedBox(width: gap, height: gap),
      if (label.isNotEmpty)
        Text(
          label,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.bold,
            color: foreground,
          ),
        ),
    ];
    Widget button = Container(
      decoration: color == null
          ? null
          : outlined(color: color!, radius: radius, shadow: shadow),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: shape,
          hoverColor: const Color(0x33ffb197),
          child: Container(
            constraints: const BoxConstraints(minHeight: 38),
            padding: padding,
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: vertical
                    ? Column(mainAxisSize: MainAxisSize.min, children: children)
                    : Row(mainAxisSize: MainAxisSize.min, children: children),
              ),
            ),
          ),
        ),
      ),
    );
    if (tooltip != null) button = Tooltip(message: tooltip!, child: button);
    return Semantics(button: true, child: button);
  }
}
