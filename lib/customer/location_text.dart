import '../core/formatters.dart';
import '../core/strings.dart';
import '../data/models.dart';

/// What to tell the customer about a delivery quote.
String quoteMessage(DeliveryQuote q, StoreStatus s) {
  if (q.ok && q.fee == null) return S.insideArea;
  if (q.ok) return S.deliveryHere(formatKm(q.distanceKm ?? 0), formatPrice(q.fee ?? 0));
  return switch (q.reason) {
    'OUT_OF_RANGE' => S.outOfRange(
      formatKm(q.radiusKm ?? s.radiusKm),
      formatKmAway(q.distanceKm ?? 0, q.radiusKm ?? s.radiusKm),
    ),
    'RIDER_UNAVAILABLE' => s.riderOffMessage.isEmpty ? S.riderOffHelp : s.riderOffMessage,
    _ => S.locationRequired,
  };
}
