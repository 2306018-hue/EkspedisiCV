<?php

namespace App\Services;

use App\Models\Product;
use App\Models\StockMutation;

class MovingAverageCostService
{
    public function computeWeightedCost(
        int $existingQty,
        int $existingCostPak,
        int $addedQty,
        int $addedCostPak
    ): int {
        $safeExistingQty = max(0, $existingQty);
        $safeAddedQty = max(0, $addedQty);
        $totalQty = $safeExistingQty + $safeAddedQty;

        if ($totalQty <= 0) {
            return $addedCostPak > 0 ? $addedCostPak : $existingCostPak;
        }

        $totalValue = ($safeExistingQty * $existingCostPak) + ($safeAddedQty * $addedCostPak);

        return (int) round($totalValue / $totalQty, 0, PHP_ROUND_HALF_UP);
    }

    public function getLatestUnitCostPak(int $tripId, int $productId, int $vehicleId): int
    {
        $latestIn = StockMutation::where('trip_id', $tripId)
            ->where('product_id', $productId)
            ->where('vehicle_id', $vehicleId)
            ->where('direction', 'in')
            ->whereNotNull('unit_cost_pak')
            ->orderByDesc('id')
            ->first();

        if ($latestIn && $latestIn->unit_cost_pak !== null) {
            return (int) $latestIn->unit_cost_pak;
        }

        $product = Product::find($productId);

        return (int) ($product?->default_modal_pak ?? 0);
    }
}
