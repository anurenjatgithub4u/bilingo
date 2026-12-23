import 'premium_store.dart';
import 'progress_store.dart';

/// The Hard difficulty (tier 3), a Premium perk.
const kHardTier = 3;

/// Whether Hard questions and the mistakes review are open: Premium only.
bool get premiumLearning => PremiumStore.instance.isPremium;

/// The difficulty the learner picked for [code] that applies now: a free
/// learner's old Hard pick counts as Auto. Null for Auto.
int? activeChoice(String code, {bool? premium}) {
  final chosen = ProgressStore.instance.chosenTier(code);
  if (chosen == kHardTier && !(premium ?? premiumLearning)) return null;
  return chosen;
}

/// The tier a feed for [code] is built at, and whether Auto may slip in
/// harder stretch items. Free learners top out at Medium: Auto never goes
/// to Hard and never stretches into it.
(int, bool) feedDifficulty(String code, {bool? premium}) {
  final hard = premium ?? premiumLearning;
  final chosen = activeChoice(code, premium: hard);
  final tier = chosen ?? ProgressStore.instance.tierOf(code);
  if (hard) return (tier, chosen == null);
  final capped = tier.clamp(1, kHardTier - 1);
  return (capped, chosen == null && capped < kHardTier - 1);
}
