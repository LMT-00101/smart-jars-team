import '../models/plan.dart';
import '../services/api_client.dart';

/// The monthly plan. Errors surface as `ApiException` (`plan_percent_not_100`,
/// `plan_not_found`, `insufficient_balance`, `jar_not_found`,
/// `validation_error`).
abstract class PlanRepository {
  /// `GET /plan`: the saved plan, or the 6-jar defaults (`exists: false`).
  Future<Plan> getPlan();

  /// `PUT /plan`: [percents] maps jar id → whole percent; must total 100.
  Future<Plan> savePlan({
    required int income,
    required Map<String, int> percents,
  });

  /// `GET /plan/progress`: this month's plan vs. reality.
  Future<PlanProgress> progress();

  /// `POST /plan/distribute`: splits [amount] from the wallet into the jars.
  Future<Distribution> distribute(int amount);
}

class ApiPlanRepository implements PlanRepository {
  ApiPlanRepository(this._api);

  final ApiClient _api;

  @override
  Future<Plan> getPlan() async {
    final json = await _api.get('/plan');
    return Plan.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<Plan> savePlan({
    required int income,
    required Map<String, int> percents,
  }) async {
    final json = await _api.put(
      '/plan',
      body: {'income': income, 'percents': percents},
    );
    return Plan.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<PlanProgress> progress() async {
    final json = await _api.get('/plan/progress');
    return PlanProgress.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<Distribution> distribute(int amount) async {
    final json = await _api.post('/plan/distribute', body: {'amount': amount});
    return Distribution.fromMap(json as Map<String, dynamic>);
  }
}
