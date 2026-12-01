/// Plan arithmetic shared with the server (`plan_service.ts`), used to preview
/// amounts while editing the plan and before distributing money. The server is
/// the source of truth; this must give the same numbers.
library;

/// A jar as far as the plan maths cares.
class PlanJar {
  const PlanJar({
    required this.id,
    required this.name,
    required this.order,
    this.isSavings = false,
  });

  final String id;
  final String name;

  /// Position of the jar (the server's `order`); breaks ties on the leftover.
  final int order;
  final bool isSavings;
}

/// Names of the 6 default jars in order, with the 6-jar method percents.
const defaultJarNames = [
  'Thiết yếu',
  'Khẩn cấp',
  'Du lịch',
  'Mua sắm',
  'Học tập',
  'Đầu tư',
];
const defaultPlanPercents = [55, 10, 10, 10, 10, 5];

/// Planned amount per jar: `floor(income × percent / 100)`. When the percents
/// total 100, the leftover dong go to the jar with the largest percent (tie →
/// lower `order`) so the amounts add up to [income]. Jars at 0% are absent.
Map<String, int> expectedAmounts(
  int income,
  List<PlanJar> jars,
  Map<String, int> percents,
) {
  final out = <String, int>{};
  var total = 0;
  var sum = 0;
  PlanJar? best;
  var bestPercent = 0;
  for (final jar in jars) {
    final percent = percents[jar.id] ?? 0;
    if (percent <= 0) continue;
    final amount = income * percent ~/ 100;
    out[jar.id] = amount;
    total += percent;
    sum += amount;
    if (best == null ||
        percent > bestPercent ||
        (percent == bestPercent && jar.order < best.order)) {
      best = jar;
      bestPercent = percent;
    }
  }
  if (total == 100 && best != null) {
    out[best.id] = (out[best.id] ?? 0) + (income - sum);
  }
  return out;
}

String _norm(String s) => s.trim().toLowerCase();

/// Default percents (55/10/10/10/10/5): matched to the default jars by name;
/// a renamed default jar keeps the percent of its slot (`order` 0–5) when no
/// jar carries that default name any more; user-made jars get 0.
Map<String, int> defaultPercents(List<PlanJar> jars) {
  final names = [for (final n in defaultJarNames) _norm(n)];
  final present = {for (final j in jars) _norm(j.name)};
  final out = <String, int>{};
  for (final jar in jars) {
    final byName = names.indexOf(_norm(jar.name));
    var percent = 0;
    if (byName >= 0) {
      percent = defaultPlanPercents[byName];
    } else if (jar.order >= 0 &&
        jar.order < names.length &&
        !present.contains(names[jar.order])) {
      percent = defaultPlanPercents[jar.order];
    }
    out[jar.id] = percent;
  }
  return out;
}
