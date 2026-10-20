/// Pure integer round-half-up moving average cost per (product_id, vehicle_id).
int computeMovingAverageCost({
  required int oldQty,
  required int oldHpp,
  required int addQty,
  required int addCost,
}) {
  if (addQty <= 0) return oldHpp;
  if (oldQty <= 0) return addCost;
  final numerator = (oldQty * oldHpp) + (addQty * addCost);
  final denominator = oldQty + addQty;
  return (numerator * 2 + denominator) ~/ (2 * denominator);
}
