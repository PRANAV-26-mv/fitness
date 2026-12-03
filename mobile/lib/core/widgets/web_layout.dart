import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/fitlife_tokens.dart';

/// Returns true when the viewport should arrange itself as a desktop/browser website.
bool useWebsiteLayout(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  return width >= (kIsWeb ? 760.0 : 900.0);
}

/// Centers page content cleanly on wide desktop screens while remaining fluid on mobile.
class WebPageContainer extends StatelessWidget {
  const WebPageContainer({
    super.key,
    required this.child,
    this.maxWidth = 1120,
    this.padding = const EdgeInsets.all(FitTokens.s16),
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final isWeb = useWebsiteLayout(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isWeb ? maxWidth : double.infinity),
        child: Padding(
          padding: isWeb ? const EdgeInsets.all(FitTokens.s24) : padding,
          child: child,
        ),
      ),
    );
  }
}
