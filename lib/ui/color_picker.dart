import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'icons.dart';
import 'tokens.dart';
import 'theme.dart';
import '../l10n/strings.dart';

/// Opens a sheet to pick any color, starting from [initial] (ARGB).
/// Returns the chosen color as opaque ARGB, or null if dismissed.
Future<int?> showColorPicker(BuildContext context, {required int initial}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
    ),
    builder: (_) => _ColorPickerSheet(initial: initial),
  );
}

/// Parses "RRGGBB" or "#RRGGBB" into opaque ARGB, or null.
int? parseHexColor(String text) {
  final hex = text.trim().replaceFirst('#', '');
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) return null;
  return 0xFF000000 | int.parse(hex, radix: 16);
}

/// "RRGGBB" for an ARGB color, alpha dropped.
String hexOf(int argb) =>
    (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

/// True when [argb] is so light that an icon drawn in it would be hard to see
/// on its pale icon box.
bool isTooLight(int argb) => Color(argb).computeLuminance() > 0.6;

class _ColorPickerSheet extends StatefulWidget {
  const _ColorPickerSheet({required this.initial});

  final int initial;

  @override
  State<_ColorPickerSheet> createState() => _ColorPickerSheetState();
}

class _ColorPickerSheetState extends State<_ColorPickerSheet> {
  late HSVColor _hsv = HSVColor.fromColor(Color(widget.initial | 0xFF000000));
  late final _hex = TextEditingController(text: hexOf(widget.initial));

  int get _argb => _hsv.toColor().toARGB32();

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _setHsv(HSVColor hsv) {
    setState(() => _hsv = hsv);
    _hex.text = hexOf(_argb);
  }

  void _onHex(String text) {
    final argb = parseHexColor(text);
    if (argb != null) setState(() => _hsv = HSVColor.fromColor(Color(argb)));
  }

  @override
  Widget build(BuildContext context) {
    final color = _hsv.toColor();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr.pickColor,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            _SatValBox(hsv: _hsv, onChanged: _setHsv),
            const SizedBox(height: 14),
            _HueSlider(hsv: _hsv, onChanged: _setHsv),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('color-hex'),
                    controller: _hex,
                    onChanged: _onHex,
                    maxLength: 6,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')),
                    ],
                    style: TextStyle(fontSize: 15, color: AppColors.ink),
                    decoration: InputDecoration(
                      prefixText: '#',
                      counterText: '',
                      filled: true,
                      fillColor: AppColors.bg,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (isTooLight(_argb)) ...[
              const SizedBox(height: 8),
              Text(
                tr.colorTooLight,
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              height: 46,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(_argb),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentFill,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontFamily: appFontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text(tr.useThisColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Saturation left→right, value top→bottom, for the current hue.
class _SatValBox extends StatelessWidget {
  const _SatValBox({required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        const height = 180.0;
        final width = box.maxWidth;
        void pick(Offset p) => onChanged(
          hsv
              .withSaturation((p.dx / width).clamp(0.0, 1.0))
              .withValue(1 - (p.dy / height).clamp(0.0, 1.0)),
        );
        return GestureDetector(
          key: const Key('color-sv'),
          onPanDown: (d) => pick(d.localPosition),
          onPanUpdate: (d) => pick(d.localPosition),
          child: SizedBox(
            height: height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(
                        colors: [
                          Colors.white,
                          HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor(),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: hsv.saturation * width - 11,
                  top: (1 - hsv.value) * height - 11,
                  child: _Thumb(color: hsv.toColor()),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HueSlider extends StatelessWidget {
  const _HueSlider({required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  static final _rainbow = [
    for (var h = 0; h <= 360; h += 60)
      HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor(),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        const height = 22.0;
        final width = box.maxWidth;
        void pick(Offset p) =>
            onChanged(hsv.withHue((p.dx / width).clamp(0.0, 1.0) * 360 % 360));
        return GestureDetector(
          key: const Key('color-hue'),
          onPanDown: (d) => pick(d.localPosition),
          onPanUpdate: (d) => pick(d.localPosition),
          child: SizedBox(
            height: height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(height / 2),
                      gradient: LinearGradient(colors: _rainbow),
                    ),
                  ),
                ),
                Positioned(
                  left: hsv.hue / 360 * width - 11,
                  top: 0,
                  child: _Thumb(
                    color: HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 4)],
        ),
      ),
    );
  }
}

/// Last swatch in a color row: a rainbow circle that opens [showColorPicker].
/// Shows [custom] filled in when the current color is not a preset.
class CustomColorSwatch extends StatelessWidget {
  const CustomColorSwatch({
    super.key,
    required this.current,
    required this.isCustom,
    required this.onPicked,
  });

  final int current;
  final bool isCustom;
  final ValueChanged<int> onPicked;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isCustom,
      label: tr.customColor,
      child: GestureDetector(
        onTap: () async {
          final picked = await showColorPicker(context, initial: current);
          if (picked != null) onPicked(picked);
        },
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isCustom ? userColor(current) : null,
            gradient: isCustom
                ? null
                : SweepGradient(colors: _HueSlider._rainbow),
            border: isCustom
                ? Border.all(color: AppColors.surface, width: 2)
                : null,
            boxShadow: isCustom
                ? [BoxShadow(color: userColor(current), spreadRadius: 2)]
                : null,
          ),
          child: Icon(
            isCustom ? Icons.edit : Icons.add,
            size: 14,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
