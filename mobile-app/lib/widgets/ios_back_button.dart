import 'package:flutter/cupertino.dart';

class IOSBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String label;
  final bool showLabel;
  final Color color; // Add color parameter

  const IOSBackButton({
    super.key,
    this.onPressed,
    this.label = 'Back',
    this.showLabel = true,
    this.color = CupertinoColors.activeBlue, // Default color
  });

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
      minimumSize: const Size(44, 44),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            CupertinoIcons.back,
            size: 22,
            color: color, // Use the color parameter
          ),
          if (showLabel) ...[
            const SizedBox(width: 2),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 17,
                  color: color, // Use the color parameter
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
