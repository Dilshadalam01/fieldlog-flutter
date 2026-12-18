import '../domain/enums/visit_outcome.dart';

extension OutcomeLabel on VisitOutcome {
  String get label => switch (this) {
    VisitOutcome.orderPlaced => 'Order placed',
    VisitOutcome.noOrder => 'No order',
    VisitOutcome.shopClosed => 'Shop closed',
  };
}
