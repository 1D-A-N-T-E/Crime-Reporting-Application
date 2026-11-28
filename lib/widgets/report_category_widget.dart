
import 'package:flutter/material.dart';


class ReportCategoryWidget extends StatelessWidget {
  final IconData? icon;
  final VoidCallback? onTap;
  final Widget? trailing;
  final String teksts;
  final Color color;
  final String? description;
  final bool selected;
  final bool horizontal;
  final double? width;
  final double? height;

  const ReportCategoryWidget({
    super.key,
    this.icon,
    this.onTap,
    this.trailing,
    required this.teksts,
    this.color = const Color.fromARGB(0, 27, 25, 25),
    this.description,
    this.selected = false,
    this.horizontal = false,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    // Šeit veidosim dažādus stilus.
    if (horizontal) {
      return buildHorizontal();
    }

    return buildDefault();
  }

  Widget buildDefault() {
    return GestureDetector(
      onTap: onTap,
      child: Container(
      width: width ?? 75,
      height: height ?? 90,
      margin: const EdgeInsets.all(5),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: color.withAlpha(selected ? 115 : 65),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: selected ? Colors.redAccent : color,
          width: selected ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null)
            Icon(icon, color: Colors.white, size: 30),
          Text(
            teksts,
            style: const TextStyle(color: Colors.white),
          ),
        ],
      ),
      ),
    );
  }

  Widget buildHorizontal() {
    return GestureDetector(
      onTap: onTap,
      child: Container(
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: selected
            ? const Color(0xFF2A151D)
            : const Color(0xFF111E2A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? Colors.redAccent : const Color(0xFF263746),
          width: selected ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: color, size: 40),
            const SizedBox(width: 15),
          ],

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                Text(
                  teksts,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                  ),
                ),
                if (description != null)
                  Text(
                    description!,
                    style: const TextStyle(
                      color: Colors.blueGrey,
                    ),
                  ),
              ],
            ),
          ),

          if (trailing != null) ...[
            const SizedBox(width: 12),
            trailing!,
          ],

          if (trailing == null)
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? Colors.red : Colors.blueGrey,
            ),
        ],
      ),
    ),
    );
  }
}
//dd
