import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../services/ad_service.dart';
import 'app_theme.dart';
import 'mascot.dart';
import 'premium_screen.dart';

/// A native ad drawn with Google's medium template. Shows nothing until an ad
/// has loaded (or at all, for Premium learners and in the first session),
/// unless [fallback] is given for when no ad comes.
class NativeAdCard extends StatefulWidget {
  const NativeAdCard({super.key, this.fallback});

  /// Shown when no ad loads, e.g. a "keep swiping" card in the feed.
  final Widget? fallback;

  @override
  State<NativeAdCard> createState() => _NativeAdCardState();
}

class _NativeAdCardState extends State<NativeAdCard> {
  NativeAd? _ad;
  bool _loaded = false;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ad != null || _failed) return;
    if (!AdService.instance.cardsEnabled) {
      _failed = true;
      return;
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Colors.white : const Color(0xFF1E2028);
    final surface = dark ? const Color(0xFF1B1D27) : Colors.white;
    _ad = NativeAd(
      adUnitId: AdService.nativeUnitId,
      request: const AdRequest(),
      listener: NativeAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          _ad = null;
          if (mounted) setState(() => _failed = true);
        },
      ),
      nativeTemplateStyle: NativeTemplateStyle(
        templateType: TemplateType.medium,
        mainBackgroundColor: surface,
        cornerRadius: 18,
        callToActionTextStyle: NativeTemplateTextStyle(
          textColor: Colors.white,
          backgroundColor: kBrandBlue,
          style: NativeTemplateFontStyle.bold,
          size: 15,
        ),
        primaryTextStyle: NativeTemplateTextStyle(
          textColor: ink,
          style: NativeTemplateFontStyle.bold,
          size: 16,
        ),
        secondaryTextStyle: NativeTemplateTextStyle(textColor: ink, size: 13),
        tertiaryTextStyle: NativeTemplateTextStyle(textColor: ink, size: 13),
      ),
    )..load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (_failed || ad == null) {
      return widget.fallback ?? const SizedBox.shrink();
    }
    if (!_loaded) {
      return widget.fallback == null
          ? const SizedBox.shrink()
          : const Center(child: CircularProgressIndicator());
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: 320,
        minHeight: 320,
        maxWidth: 480,
        maxHeight: 380,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: AdWidget(ad: ad),
      ),
    );
  }
}

/// A full page in the reels feed holding one native ad. When no ad loads it
/// is a light "keep going" page, so the swipe never lands on nothing.
class FeedAdPage extends StatelessWidget {
  const FeedAdPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
      child: Center(
        child: NativeAdCard(
          fallback: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Mascot(size: 110, mood: GhostMood.happy),
              const SizedBox(height: 12),
              Text(
                'Keep going!',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Swipe up for the next reel',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Offers a rewarded ad for [reward] ("10 more reels"), plus Premium when
/// [premiumReason] is given. True once the ad was watched to the end.
Future<bool> offerRewardedAd(
  BuildContext context, {
  required String title,
  required String reward,
  IconData icon = Icons.play_circle_fill_rounded,
  String? premiumReason,
}) async {
  // Loads while the learner reads the offer.
  AdService.instance.preloadRewarded();
  final watch = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (sheet) {
      final theme = Theme.of(sheet);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(icon, size: 48, color: kBrandBlue),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Watch a short ad to get $reward.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => Navigator.pop(sheet, true),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Watch ad: $reward'),
              ),
              if (premiumReason != null) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () {
                    Navigator.pop(sheet, false);
                    showPremium(context, reason: premiumReason);
                  },
                  child: const Text('Go Premium: no limits, no ads'),
                ),
              ],
              TextButton(
                onPressed: () => Navigator.pop(sheet, false),
                child: const Text('Not now'),
              ),
            ],
          ),
        ),
      );
    },
  );
  if (watch != true) return false;
  final earned = await AdService.instance.showRewarded();
  if (!earned && context.mounted) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text('No reward this time. Try again in a minute.'),
      ),
    );
  }
  return earned;
}
