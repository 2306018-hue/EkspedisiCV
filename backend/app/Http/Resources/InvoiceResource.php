<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class InvoiceResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $isBos = $request->user()?->isBos() ?? false;

        return [
            'id' => $this->id,
            'client_uuid' => $this->client_uuid,
            'trip_id' => (int) $this->trip_id,
            'store_id' => (int) $this->store_id,
            'visit_id' => (int) $this->visit_id,
            'invoice_no' => $this->invoice_no,
            'gross_total' => (int) $this->gross_total,
            'bs_deduction_total' => (int) $this->bs_deduction_total,
            'deposit_used' => (int) $this->deposit_used,
            'net_payable' => (int) $this->net_payable,
            'paid_amount' => (int) $this->paid_amount,
            'cash_received' => (int) $this->cash_received,
            'change_amount' => (int) $this->change_amount,
            'payment_status' => $this->payment_status,
            'due_date' => $this->due_date?->toDateString(),
            'is_revised' => (bool) $this->is_revised,
            'printed_at' => $this->printed_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'store' => new StoreResource($this->whenLoaded('store')),
            'items' => $this->whenLoaded('items', fn () => $this->items->map(function ($item) use ($isBos) {
                return [
                    'id' => $item->id,
                    'product_id' => (int) $item->product_id,
                    'qty_bal' => (int) $item->qty_bal,
                    'qty_pak_remainder' => (int) $item->qty_pak_remainder,
                    'qty_pak_total' => (int) $item->qty_pak_total,
                    'sell_price_pak' => (int) $item->sell_price_pak,
                    'subtotal' => (int) $item->subtotal,
                    'allocations' => $item->relationLoaded('allocations')
                        ? $item->allocations->map(function ($alloc) use ($isBos) {
                            $arr = [
                                'vehicle_id' => (int) $alloc->vehicle_id,
                                'qty_pak' => (int) $alloc->qty_pak,
                            ];
                            if ($isBos) {
                                $arr['unit_cost_pak'] = $alloc->unit_cost_pak !== null ? (int) $alloc->unit_cost_pak : null;
                            }

                            return $arr;
                        })->values()
                        : [],
                ];
            })->values()),
            'payments' => $this->whenLoaded('payments'),
        ];
    }
}
