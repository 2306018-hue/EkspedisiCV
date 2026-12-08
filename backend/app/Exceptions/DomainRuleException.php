<?php

namespace App\Exceptions;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use RuntimeException;

class DomainRuleException extends RuntimeException
{
    /**
     * @param  array<string, array<int, string>>  $errors
     */
    public function __construct(
        string $message,
        public readonly int $httpStatus = 422,
        public readonly string $errorCode = 'DOMAIN_RULE_VIOLATION',
        public readonly array $errors = [],
    ) {
        parent::__construct($message, $httpStatus);
    }

    public function render(Request $request): JsonResponse
    {
        return response()->json([
            'message' => $this->getMessage(),
            'errors' => $this->errors !== [] ? $this->errors : ['domain' => [$this->getMessage()]],
            'code' => $this->errorCode,
        ], $this->httpStatus);
    }
}
