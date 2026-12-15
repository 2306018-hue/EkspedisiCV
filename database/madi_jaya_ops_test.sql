-- --------------------------------------------------------
-- Host:                         127.0.0.1
-- Server version:               8.0.30 - MySQL Community Server - GPL
-- Server OS:                    Win64
-- HeidiSQL Version:             12.1.0.6537
-- --------------------------------------------------------

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET NAMES utf8 */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;


-- Dumping database structure for madi_jaya_ops_test
CREATE DATABASE IF NOT EXISTS `madi_jaya_ops_test` /*!40100 DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci */ /*!80016 DEFAULT ENCRYPTION='N' */;
USE `madi_jaya_ops_test`;

-- Dumping structure for table madi_jaya_ops_test.audit_logs
CREATE TABLE IF NOT EXISTS `audit_logs` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `actor_id` bigint unsigned NOT NULL,
  `action` varchar(80) COLLATE utf8mb4_unicode_ci NOT NULL,
  `target_type` varchar(80) COLLATE utf8mb4_unicode_ci NOT NULL,
  `target_id` bigint unsigned NOT NULL,
  `reason` text COLLATE utf8mb4_unicode_ci NOT NULL,
  `before_json` json DEFAULT NULL,
  `after_json` json DEFAULT NULL,
  `device_id` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL,
  `created_at` timestamp NOT NULL,
  PRIMARY KEY (`id`),
  KEY `audit_logs_actor_id_foreign` (`actor_id`),
  CONSTRAINT `audit_logs_actor_id_foreign` FOREIGN KEY (`actor_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=9 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.bs_categories
CREATE TABLE IF NOT EXISTS `bs_categories` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `code` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL,
  `name` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `default_warehouse_id` bigint unsigned DEFAULT NULL,
  `deduction_value` bigint NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `bs_categories_code_unique` (`code`),
  KEY `bs_categories_default_warehouse_id_foreign` (`default_warehouse_id`),
  CONSTRAINT `bs_categories_default_warehouse_id_foreign` FOREIGN KEY (`default_warehouse_id`) REFERENCES `warehouses` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB AUTO_INCREMENT=13 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.bs_returns
CREATE TABLE IF NOT EXISTS `bs_returns` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `trip_id` bigint unsigned NOT NULL,
  `store_id` bigint unsigned NOT NULL,
  `visit_id` bigint unsigned NOT NULL,
  `invoice_id` bigint unsigned DEFAULT NULL,
  `total_bs_value` bigint NOT NULL,
  `deducted_to_invoice` bigint NOT NULL DEFAULT '0',
  `excess_to_deposit` bigint NOT NULL DEFAULT '0',
  `created_by` bigint unsigned NOT NULL,
  `created_at` timestamp NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `bs_returns_client_uuid_unique` (`client_uuid`),
  KEY `bs_returns_trip_id_foreign` (`trip_id`),
  KEY `bs_returns_store_id_foreign` (`store_id`),
  KEY `bs_returns_visit_id_foreign` (`visit_id`),
  KEY `bs_returns_invoice_id_foreign` (`invoice_id`),
  KEY `bs_returns_created_by_foreign` (`created_by`),
  CONSTRAINT `bs_returns_created_by_foreign` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`),
  CONSTRAINT `bs_returns_invoice_id_foreign` FOREIGN KEY (`invoice_id`) REFERENCES `invoices` (`id`),
  CONSTRAINT `bs_returns_store_id_foreign` FOREIGN KEY (`store_id`) REFERENCES `stores` (`id`),
  CONSTRAINT `bs_returns_trip_id_foreign` FOREIGN KEY (`trip_id`) REFERENCES `trips` (`id`),
  CONSTRAINT `bs_returns_visit_id_foreign` FOREIGN KEY (`visit_id`) REFERENCES `store_visits` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.bs_return_items
CREATE TABLE IF NOT EXISTS `bs_return_items` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `bs_return_id` bigint unsigned NOT NULL,
  `bs_category_id` bigint unsigned NOT NULL,
  `product_id` bigint unsigned DEFAULT NULL,
  `warehouse_id` bigint unsigned DEFAULT NULL,
  `qty_pak` int unsigned NOT NULL,
  `unit_value` bigint NOT NULL,
  `subtotal_value` bigint NOT NULL,
  `notes` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `bs_return_items_bs_return_id_foreign` (`bs_return_id`),
  KEY `bs_return_items_bs_category_id_foreign` (`bs_category_id`),
  KEY `bs_return_items_product_id_foreign` (`product_id`),
  KEY `bs_return_items_warehouse_id_foreign` (`warehouse_id`),
  CONSTRAINT `bs_return_items_bs_category_id_foreign` FOREIGN KEY (`bs_category_id`) REFERENCES `bs_categories` (`id`),
  CONSTRAINT `bs_return_items_bs_return_id_foreign` FOREIGN KEY (`bs_return_id`) REFERENCES `bs_returns` (`id`) ON DELETE CASCADE,
  CONSTRAINT `bs_return_items_product_id_foreign` FOREIGN KEY (`product_id`) REFERENCES `products` (`id`),
  CONSTRAINT `bs_return_items_warehouse_id_foreign` FOREIGN KEY (`warehouse_id`) REFERENCES `warehouses` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.cache
CREATE TABLE IF NOT EXISTS `cache` (
  `key` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `value` mediumtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `expiration` bigint NOT NULL,
  PRIMARY KEY (`key`),
  KEY `cache_expiration_index` (`expiration`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.cache_locks
CREATE TABLE IF NOT EXISTS `cache_locks` (
  `key` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `owner` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `expiration` bigint NOT NULL,
  PRIMARY KEY (`key`),
  KEY `cache_locks_expiration_index` (`expiration`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.failed_jobs
CREATE TABLE IF NOT EXISTS `failed_jobs` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `uuid` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `connection` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `queue` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `payload` longtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `exception` longtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `failed_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `failed_jobs_uuid_unique` (`uuid`),
  KEY `failed_jobs_connection_queue_failed_at_index` (`connection`,`queue`,`failed_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.idempotency_keys
CREATE TABLE IF NOT EXISTS `idempotency_keys` (
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `user_id` bigint unsigned DEFAULT NULL,
  `device_id` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `endpoint` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `http_method` varchar(10) COLLATE utf8mb4_unicode_ci NOT NULL,
  `response_code` smallint unsigned NOT NULL,
  `response_body_json` json NOT NULL,
  `created_at` timestamp NOT NULL,
  PRIMARY KEY (`client_uuid`),
  KEY `idempotency_keys_user_id_foreign` (`user_id`),
  CONSTRAINT `idempotency_keys_user_id_foreign` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.invoices
CREATE TABLE IF NOT EXISTS `invoices` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `trip_id` bigint unsigned NOT NULL,
  `store_id` bigint unsigned NOT NULL,
  `visit_id` bigint unsigned NOT NULL,
  `invoice_no` varchar(60) COLLATE utf8mb4_unicode_ci NOT NULL,
  `gross_total` bigint NOT NULL,
  `bs_deduction_total` bigint NOT NULL DEFAULT '0',
  `deposit_used` bigint NOT NULL DEFAULT '0',
  `net_payable` bigint NOT NULL,
  `paid_amount` bigint NOT NULL DEFAULT '0',
  `cash_received` bigint NOT NULL DEFAULT '0',
  `change_amount` bigint NOT NULL DEFAULT '0',
  `payment_status` enum('paid','partial','unpaid') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'unpaid',
  `due_date` date DEFAULT NULL,
  `is_revised` tinyint(1) NOT NULL DEFAULT '0',
  `printed_at` timestamp NULL DEFAULT NULL,
  `created_by` bigint unsigned NOT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `invoices_client_uuid_unique` (`client_uuid`),
  UNIQUE KEY `invoices_invoice_no_unique` (`invoice_no`),
  KEY `invoices_store_id_foreign` (`store_id`),
  KEY `invoices_visit_id_foreign` (`visit_id`),
  KEY `invoices_created_by_foreign` (`created_by`),
  KEY `idx_invoices_trip_store` (`trip_id`,`store_id`),
  CONSTRAINT `invoices_created_by_foreign` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`),
  CONSTRAINT `invoices_store_id_foreign` FOREIGN KEY (`store_id`) REFERENCES `stores` (`id`),
  CONSTRAINT `invoices_trip_id_foreign` FOREIGN KEY (`trip_id`) REFERENCES `trips` (`id`),
  CONSTRAINT `invoices_visit_id_foreign` FOREIGN KEY (`visit_id`) REFERENCES `store_visits` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.invoice_items
CREATE TABLE IF NOT EXISTS `invoice_items` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `invoice_id` bigint unsigned NOT NULL,
  `product_id` bigint unsigned NOT NULL,
  `qty_bal` int unsigned NOT NULL DEFAULT '0',
  `qty_pak_remainder` int unsigned NOT NULL DEFAULT '0',
  `qty_pak_total` int unsigned NOT NULL,
  `sell_price_pak` bigint NOT NULL,
  `subtotal` bigint NOT NULL,
  PRIMARY KEY (`id`),
  KEY `invoice_items_invoice_id_foreign` (`invoice_id`),
  KEY `invoice_items_product_id_foreign` (`product_id`),
  CONSTRAINT `invoice_items_invoice_id_foreign` FOREIGN KEY (`invoice_id`) REFERENCES `invoices` (`id`) ON DELETE CASCADE,
  CONSTRAINT `invoice_items_product_id_foreign` FOREIGN KEY (`product_id`) REFERENCES `products` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.invoice_item_allocations
CREATE TABLE IF NOT EXISTS `invoice_item_allocations` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `invoice_item_id` bigint unsigned NOT NULL,
  `vehicle_id` bigint unsigned NOT NULL,
  `qty_pak` int unsigned NOT NULL,
  `unit_cost_pak` bigint DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `invoice_item_allocations_invoice_item_id_foreign` (`invoice_item_id`),
  KEY `invoice_item_allocations_vehicle_id_foreign` (`vehicle_id`),
  CONSTRAINT `invoice_item_allocations_invoice_item_id_foreign` FOREIGN KEY (`invoice_item_id`) REFERENCES `invoice_items` (`id`) ON DELETE CASCADE,
  CONSTRAINT `invoice_item_allocations_vehicle_id_foreign` FOREIGN KEY (`vehicle_id`) REFERENCES `vehicles` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.jobs
CREATE TABLE IF NOT EXISTS `jobs` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `queue` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `payload` longtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `attempts` smallint unsigned NOT NULL,
  `reserved_at` int unsigned DEFAULT NULL,
  `available_at` int unsigned NOT NULL,
  `created_at` int unsigned NOT NULL,
  PRIMARY KEY (`id`),
  KEY `jobs_queue_index` (`queue`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.job_batches
CREATE TABLE IF NOT EXISTS `job_batches` (
  `id` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `name` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `total_jobs` int NOT NULL,
  `pending_jobs` int NOT NULL,
  `failed_jobs` int NOT NULL,
  `failed_job_ids` longtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `options` mediumtext COLLATE utf8mb4_unicode_ci,
  `cancelled_at` int DEFAULT NULL,
  `created_at` int NOT NULL,
  `finished_at` int DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.migrations
CREATE TABLE IF NOT EXISTS `migrations` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `migration` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `batch` int NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=10 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.ocr_drafts
CREATE TABLE IF NOT EXISTS `ocr_drafts` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `trip_id` bigint unsigned NOT NULL,
  `warehouse_id` bigint unsigned NOT NULL,
  `invoice_no` varchar(80) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `photo_path` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `raw_ocr_text` longtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `items_json` json NOT NULL,
  `status` enum('draft','finalized') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'draft',
  `created_by` bigint unsigned NOT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `ocr_drafts_client_uuid_unique` (`client_uuid`),
  KEY `ocr_drafts_trip_id_foreign` (`trip_id`),
  KEY `ocr_drafts_warehouse_id_foreign` (`warehouse_id`),
  KEY `ocr_drafts_created_by_foreign` (`created_by`),
  CONSTRAINT `ocr_drafts_created_by_foreign` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`),
  CONSTRAINT `ocr_drafts_trip_id_foreign` FOREIGN KEY (`trip_id`) REFERENCES `trips` (`id`),
  CONSTRAINT `ocr_drafts_warehouse_id_foreign` FOREIGN KEY (`warehouse_id`) REFERENCES `warehouses` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.password_reset_tokens
CREATE TABLE IF NOT EXISTS `password_reset_tokens` (
  `email` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `token` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.payments
CREATE TABLE IF NOT EXISTS `payments` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `trip_id` bigint unsigned NOT NULL,
  `store_id` bigint unsigned NOT NULL,
  `visit_id` bigint unsigned DEFAULT NULL,
  `invoice_id` bigint unsigned DEFAULT NULL,
  `method` enum('cash','bank_transfer') COLLATE utf8mb4_unicode_ci NOT NULL,
  `payment_scope` enum('new_invoice','old_receivable') COLLATE utf8mb4_unicode_ci NOT NULL,
  `amount` bigint NOT NULL,
  `cash_received` bigint NOT NULL DEFAULT '0',
  `change_amount` bigint NOT NULL DEFAULT '0',
  `validation_status` enum('confirmed','pending','rejected') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'confirmed',
  `created_by` bigint unsigned NOT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `payments_client_uuid_unique` (`client_uuid`),
  KEY `payments_store_id_foreign` (`store_id`),
  KEY `payments_visit_id_foreign` (`visit_id`),
  KEY `payments_invoice_id_foreign` (`invoice_id`),
  KEY `payments_created_by_foreign` (`created_by`),
  KEY `idx_payments_trip_store` (`trip_id`,`store_id`),
  CONSTRAINT `payments_created_by_foreign` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`),
  CONSTRAINT `payments_invoice_id_foreign` FOREIGN KEY (`invoice_id`) REFERENCES `invoices` (`id`),
  CONSTRAINT `payments_store_id_foreign` FOREIGN KEY (`store_id`) REFERENCES `stores` (`id`),
  CONSTRAINT `payments_trip_id_foreign` FOREIGN KEY (`trip_id`) REFERENCES `trips` (`id`),
  CONSTRAINT `payments_visit_id_foreign` FOREIGN KEY (`visit_id`) REFERENCES `store_visits` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.personal_access_tokens
CREATE TABLE IF NOT EXISTS `personal_access_tokens` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `tokenable_type` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `tokenable_id` bigint unsigned NOT NULL,
  `name` text COLLATE utf8mb4_unicode_ci NOT NULL,
  `token` varchar(64) COLLATE utf8mb4_unicode_ci NOT NULL,
  `abilities` text COLLATE utf8mb4_unicode_ci,
  `last_used_at` timestamp NULL DEFAULT NULL,
  `expires_at` timestamp NULL DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `personal_access_tokens_token_unique` (`token`),
  KEY `personal_access_tokens_tokenable_type_tokenable_id_index` (`tokenable_type`,`tokenable_id`),
  KEY `personal_access_tokens_expires_at_index` (`expires_at`)
) ENGINE=InnoDB AUTO_INCREMENT=8 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.products
CREATE TABLE IF NOT EXISTS `products` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `warehouse_id` bigint unsigned DEFAULT NULL,
  `code` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL,
  `name` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `description` text COLLATE utf8mb4_unicode_ci,
  `pak_per_bal` int unsigned NOT NULL,
  `pak_per_dus` int unsigned DEFAULT NULL,
  `default_modal_pak` bigint DEFAULT NULL,
  `default_sell_price_pak` bigint NOT NULL,
  `image_path` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `products_code_unique` (`code`),
  KEY `products_warehouse_id_foreign` (`warehouse_id`),
  CONSTRAINT `products_warehouse_id_foreign` FOREIGN KEY (`warehouse_id`) REFERENCES `warehouses` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB AUTO_INCREMENT=25 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.product_aliases
CREATE TABLE IF NOT EXISTS `product_aliases` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `warehouse_id` bigint unsigned NOT NULL,
  `raw_alias` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `normalized_alias` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `product_id` bigint unsigned NOT NULL,
  `created_at` timestamp NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `idx_product_aliases_lookup` (`warehouse_id`,`normalized_alias`),
  KEY `product_aliases_product_id_foreign` (`product_id`),
  CONSTRAINT `product_aliases_product_id_foreign` FOREIGN KEY (`product_id`) REFERENCES `products` (`id`) ON DELETE CASCADE,
  CONSTRAINT `product_aliases_warehouse_id_foreign` FOREIGN KEY (`warehouse_id`) REFERENCES `warehouses` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=21 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.sessions
CREATE TABLE IF NOT EXISTS `sessions` (
  `id` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `user_id` bigint unsigned DEFAULT NULL,
  `ip_address` varchar(45) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `user_agent` text COLLATE utf8mb4_unicode_ci,
  `payload` longtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `last_activity` int NOT NULL,
  PRIMARY KEY (`id`),
  KEY `sessions_user_id_index` (`user_id`),
  KEY `sessions_last_activity_index` (`last_activity`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.stock_mutations
CREATE TABLE IF NOT EXISTS `stock_mutations` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `trip_id` bigint unsigned NOT NULL,
  `product_id` bigint unsigned NOT NULL,
  `vehicle_id` bigint unsigned NOT NULL,
  `direction` enum('in','out') COLLATE utf8mb4_unicode_ci NOT NULL,
  `type` enum('carry_over','purchase_in','transfer_in','transfer_out','sale_out','revision_in','revision_out','transit_damage') COLLATE utf8mb4_unicode_ci NOT NULL,
  `qty_pak` int unsigned NOT NULL,
  `unit_cost_pak` bigint DEFAULT NULL,
  `reference_type` varchar(60) COLLATE utf8mb4_unicode_ci NOT NULL,
  `reference_id` bigint unsigned NOT NULL,
  `reason` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `created_by` bigint unsigned NOT NULL,
  `created_at` timestamp NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `stock_mutations_client_uuid_unique` (`client_uuid`),
  KEY `stock_mutations_product_id_foreign` (`product_id`),
  KEY `stock_mutations_vehicle_id_foreign` (`vehicle_id`),
  KEY `stock_mutations_created_by_foreign` (`created_by`),
  KEY `idx_stock_mutations_lookup` (`trip_id`,`product_id`,`vehicle_id`),
  CONSTRAINT `stock_mutations_created_by_foreign` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`),
  CONSTRAINT `stock_mutations_product_id_foreign` FOREIGN KEY (`product_id`) REFERENCES `products` (`id`),
  CONSTRAINT `stock_mutations_trip_id_foreign` FOREIGN KEY (`trip_id`) REFERENCES `trips` (`id`),
  CONSTRAINT `stock_mutations_vehicle_id_foreign` FOREIGN KEY (`vehicle_id`) REFERENCES `vehicles` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=8 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.stock_transfers
CREATE TABLE IF NOT EXISTS `stock_transfers` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `trip_id` bigint unsigned NOT NULL,
  `from_vehicle_id` bigint unsigned NOT NULL,
  `to_vehicle_id` bigint unsigned NOT NULL,
  `product_id` bigint unsigned NOT NULL,
  `qty_pak` int unsigned NOT NULL,
  `unit_cost_pak` bigint DEFAULT NULL,
  `notes` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `created_by` bigint unsigned NOT NULL,
  `created_at` timestamp NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `stock_transfers_client_uuid_unique` (`client_uuid`),
  KEY `stock_transfers_trip_id_foreign` (`trip_id`),
  KEY `stock_transfers_from_vehicle_id_foreign` (`from_vehicle_id`),
  KEY `stock_transfers_to_vehicle_id_foreign` (`to_vehicle_id`),
  KEY `stock_transfers_product_id_foreign` (`product_id`),
  KEY `stock_transfers_created_by_foreign` (`created_by`),
  CONSTRAINT `stock_transfers_created_by_foreign` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`),
  CONSTRAINT `stock_transfers_from_vehicle_id_foreign` FOREIGN KEY (`from_vehicle_id`) REFERENCES `vehicles` (`id`),
  CONSTRAINT `stock_transfers_product_id_foreign` FOREIGN KEY (`product_id`) REFERENCES `products` (`id`),
  CONSTRAINT `stock_transfers_to_vehicle_id_foreign` FOREIGN KEY (`to_vehicle_id`) REFERENCES `vehicles` (`id`),
  CONSTRAINT `stock_transfers_trip_id_foreign` FOREIGN KEY (`trip_id`) REFERENCES `trips` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.stores
CREATE TABLE IF NOT EXISTS `stores` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `code` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL,
  `qr_token` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL,
  `name` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `owner_name` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `phone` varchar(50) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `address` text COLLATE utf8mb4_unicode_ci,
  `deposit_balance` bigint NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `stores_client_uuid_unique` (`client_uuid`),
  UNIQUE KEY `stores_code_unique` (`code`),
  UNIQUE KEY `stores_qr_token_unique` (`qr_token`)
) ENGINE=InnoDB AUTO_INCREMENT=21 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.store_deposit_mutations
CREATE TABLE IF NOT EXISTS `store_deposit_mutations` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `store_id` bigint unsigned NOT NULL,
  `trip_id` bigint unsigned NOT NULL,
  `direction` enum('credit','debit') COLLATE utf8mb4_unicode_ci NOT NULL,
  `amount` bigint NOT NULL,
  `reference_type` varchar(60) COLLATE utf8mb4_unicode_ci NOT NULL,
  `reference_id` bigint unsigned NOT NULL,
  `created_at` timestamp NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `store_deposit_mutations_client_uuid_unique` (`client_uuid`),
  KEY `store_deposit_mutations_store_id_foreign` (`store_id`),
  KEY `store_deposit_mutations_trip_id_foreign` (`trip_id`),
  CONSTRAINT `store_deposit_mutations_store_id_foreign` FOREIGN KEY (`store_id`) REFERENCES `stores` (`id`),
  CONSTRAINT `store_deposit_mutations_trip_id_foreign` FOREIGN KEY (`trip_id`) REFERENCES `trips` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.store_product_prices
CREATE TABLE IF NOT EXISTS `store_product_prices` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `store_id` bigint unsigned NOT NULL,
  `product_id` bigint unsigned NOT NULL,
  `sell_price_pak` bigint NOT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `store_product_prices_store_id_product_id_unique` (`store_id`,`product_id`),
  KEY `store_product_prices_product_id_foreign` (`product_id`),
  CONSTRAINT `store_product_prices_product_id_foreign` FOREIGN KEY (`product_id`) REFERENCES `products` (`id`) ON DELETE CASCADE,
  CONSTRAINT `store_product_prices_store_id_foreign` FOREIGN KEY (`store_id`) REFERENCES `stores` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=9 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.store_visits
CREATE TABLE IF NOT EXISTS `store_visits` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `trip_id` bigint unsigned NOT NULL,
  `store_id` bigint unsigned NOT NULL,
  `visit_mode` enum('new_sale','pay_receivable','bs_return_only') COLLATE utf8mb4_unicode_ci NOT NULL,
  `entry_method` enum('qr_scan','manual_code') COLLATE utf8mb4_unicode_ci NOT NULL,
  `manual_code_reason` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `arrears_override_reason` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `started_at` timestamp NOT NULL,
  `ended_at` timestamp NULL DEFAULT NULL,
  `created_by` bigint unsigned NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `store_visits_client_uuid_unique` (`client_uuid`),
  KEY `store_visits_trip_id_foreign` (`trip_id`),
  KEY `store_visits_store_id_foreign` (`store_id`),
  KEY `store_visits_created_by_foreign` (`created_by`),
  CONSTRAINT `store_visits_created_by_foreign` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`),
  CONSTRAINT `store_visits_store_id_foreign` FOREIGN KEY (`store_id`) REFERENCES `stores` (`id`),
  CONSTRAINT `store_visits_trip_id_foreign` FOREIGN KEY (`trip_id`) REFERENCES `trips` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.trips
CREATE TABLE IF NOT EXISTS `trips` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `trip_code` varchar(60) COLLATE utf8mb4_unicode_ci NOT NULL,
  `status` enum('prep','active','closed') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'prep',
  `opening_cash` bigint NOT NULL DEFAULT '0',
  `primary_device_id` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `started_at` timestamp NULL DEFAULT NULL,
  `closed_at` timestamp NULL DEFAULT NULL,
  `created_by` bigint unsigned NOT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `trips_client_uuid_unique` (`client_uuid`),
  UNIQUE KEY `trips_trip_code_unique` (`trip_code`),
  KEY `trips_created_by_foreign` (`created_by`),
  CONSTRAINT `trips_created_by_foreign` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.trip_closings
CREATE TABLE IF NOT EXISTS `trip_closings` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `trip_id` bigint unsigned NOT NULL,
  `opening_cash` bigint NOT NULL DEFAULT '0',
  `cash_new_invoices` bigint NOT NULL DEFAULT '0',
  `cash_old_receivables` bigint NOT NULL DEFAULT '0',
  `total_expenses` bigint NOT NULL DEFAULT '0',
  `kas_wajib_setor` bigint NOT NULL DEFAULT '0',
  `gross_revenue` bigint NOT NULL DEFAULT '0',
  `total_hpp` bigint NOT NULL DEFAULT '0',
  `gross_profit` bigint NOT NULL DEFAULT '0',
  `bs_variance_total` bigint NOT NULL DEFAULT '0',
  `crew_commission` bigint NOT NULL DEFAULT '0',
  `net_profit` bigint NOT NULL DEFAULT '0',
  `reconciliation_note` text COLLATE utf8mb4_unicode_ci,
  `bs_recap_json` json NOT NULL,
  `closed_by` bigint unsigned NOT NULL,
  `closed_at` timestamp NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `trip_closings_client_uuid_unique` (`client_uuid`),
  UNIQUE KEY `trip_closings_trip_id_unique` (`trip_id`),
  KEY `trip_closings_closed_by_foreign` (`closed_by`),
  CONSTRAINT `trip_closings_closed_by_foreign` FOREIGN KEY (`closed_by`) REFERENCES `users` (`id`),
  CONSTRAINT `trip_closings_trip_id_foreign` FOREIGN KEY (`trip_id`) REFERENCES `trips` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.trip_expenses
CREATE TABLE IF NOT EXISTS `trip_expenses` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `trip_id` bigint unsigned NOT NULL,
  `category` varchar(80) COLLATE utf8mb4_unicode_ci NOT NULL,
  `description` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `amount` bigint NOT NULL,
  `created_by` bigint unsigned NOT NULL,
  `created_at` timestamp NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `trip_expenses_client_uuid_unique` (`client_uuid`),
  KEY `trip_expenses_trip_id_foreign` (`trip_id`),
  KEY `trip_expenses_created_by_foreign` (`created_by`),
  CONSTRAINT `trip_expenses_created_by_foreign` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`),
  CONSTRAINT `trip_expenses_trip_id_foreign` FOREIGN KEY (`trip_id`) REFERENCES `trips` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.trip_vehicles
CREATE TABLE IF NOT EXISTS `trip_vehicles` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `trip_id` bigint unsigned NOT NULL,
  `vehicle_id` bigint unsigned NOT NULL,
  `deduction_priority` int unsigned NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `trip_vehicles_trip_id_vehicle_id_unique` (`trip_id`,`vehicle_id`),
  KEY `trip_vehicles_vehicle_id_foreign` (`vehicle_id`),
  CONSTRAINT `trip_vehicles_trip_id_foreign` FOREIGN KEY (`trip_id`) REFERENCES `trips` (`id`) ON DELETE CASCADE,
  CONSTRAINT `trip_vehicles_vehicle_id_foreign` FOREIGN KEY (`vehicle_id`) REFERENCES `vehicles` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=5 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.users
CREATE TABLE IF NOT EXISTS `users` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `username` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `email` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `email_verified_at` timestamp NULL DEFAULT NULL,
  `password` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `role` enum('bos','kru') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'kru',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `remember_token` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `users_username_unique` (`username`),
  UNIQUE KEY `users_email_unique` (`email`)
) ENGINE=InnoDB AUTO_INCREMENT=9 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.vehicles
CREATE TABLE IF NOT EXISTS `vehicles` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `code` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL,
  `name` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `plate_number` varchar(50) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `vehicle_type` varchar(80) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'Box',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `vehicles_code_unique` (`code`),
  UNIQUE KEY `vehicles_plate_number_unique` (`plate_number`)
) ENGINE=InnoDB AUTO_INCREMENT=14 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.warehouses
CREATE TABLE IF NOT EXISTS `warehouses` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `code` varchar(50) COLLATE utf8mb4_unicode_ci NOT NULL,
  `name` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `address` text COLLATE utf8mb4_unicode_ci,
  `phone` varchar(50) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `payable_balance` bigint NOT NULL DEFAULT '0',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `warehouses_code_unique` (`code`)
) ENGINE=InnoDB AUTO_INCREMENT=13 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.warehouse_purchases
CREATE TABLE IF NOT EXISTS `warehouse_purchases` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `client_uuid` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `trip_id` bigint unsigned NOT NULL,
  `warehouse_id` bigint unsigned NOT NULL,
  `invoice_no` varchar(80) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `source_type` enum('manual','ocr') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'manual',
  `photo_path` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `total_cost` bigint NOT NULL DEFAULT '0',
  `paid_amount` bigint NOT NULL DEFAULT '0',
  `payment_status` enum('paid','partial','unpaid') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'paid',
  `bs_origin_total` bigint NOT NULL DEFAULT '0',
  `bs_credit_actual` bigint NOT NULL DEFAULT '0',
  `bs_variance` bigint NOT NULL DEFAULT '0',
  `purchased_at` timestamp NOT NULL,
  `created_by` bigint unsigned NOT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `warehouse_purchases_client_uuid_unique` (`client_uuid`),
  KEY `warehouse_purchases_trip_id_foreign` (`trip_id`),
  KEY `warehouse_purchases_warehouse_id_foreign` (`warehouse_id`),
  KEY `warehouse_purchases_created_by_foreign` (`created_by`),
  CONSTRAINT `warehouse_purchases_created_by_foreign` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`),
  CONSTRAINT `warehouse_purchases_trip_id_foreign` FOREIGN KEY (`trip_id`) REFERENCES `trips` (`id`),
  CONSTRAINT `warehouse_purchases_warehouse_id_foreign` FOREIGN KEY (`warehouse_id`) REFERENCES `warehouses` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

-- Dumping structure for table madi_jaya_ops_test.warehouse_purchase_items
CREATE TABLE IF NOT EXISTS `warehouse_purchase_items` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `purchase_id` bigint unsigned NOT NULL,
  `product_id` bigint unsigned NOT NULL,
  `vehicle_id` bigint unsigned NOT NULL,
  `qty_bal` int unsigned NOT NULL DEFAULT '0',
  `qty_pak_remainder` int unsigned NOT NULL DEFAULT '0',
  `qty_pak_total` int unsigned NOT NULL,
  `unit_cost_pak` bigint NOT NULL DEFAULT '0',
  `subtotal_cost` bigint NOT NULL DEFAULT '0',
  PRIMARY KEY (`id`),
  KEY `warehouse_purchase_items_purchase_id_foreign` (`purchase_id`),
  KEY `warehouse_purchase_items_product_id_foreign` (`product_id`),
  KEY `warehouse_purchase_items_vehicle_id_foreign` (`vehicle_id`),
  CONSTRAINT `warehouse_purchase_items_product_id_foreign` FOREIGN KEY (`product_id`) REFERENCES `products` (`id`),
  CONSTRAINT `warehouse_purchase_items_purchase_id_foreign` FOREIGN KEY (`purchase_id`) REFERENCES `warehouse_purchases` (`id`) ON DELETE CASCADE,
  CONSTRAINT `warehouse_purchase_items_vehicle_id_foreign` FOREIGN KEY (`vehicle_id`) REFERENCES `vehicles` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Data exporting was unselected.

/*!40103 SET TIME_ZONE=IFNULL(@OLD_TIME_ZONE, 'system') */;
/*!40101 SET SQL_MODE=IFNULL(@OLD_SQL_MODE, '') */;
/*!40014 SET FOREIGN_KEY_CHECKS=IFNULL(@OLD_FOREIGN_KEY_CHECKS, 1) */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40111 SET SQL_NOTES=IFNULL(@OLD_SQL_NOTES, 1) */;
