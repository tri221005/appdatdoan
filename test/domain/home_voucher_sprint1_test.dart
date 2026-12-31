import 'package:doan_app_dacdoan/data/seed_catalog.dart';
import 'package:doan_app_dacdoan/domain/models/cart.dart';
import 'package:doan_app_dacdoan/domain/models/restaurant.dart';
import 'package:doan_app_dacdoan/domain/services/price_calculator.dart';
import 'package:doan_app_dacdoan/domain/services/restaurant_filter_engine.dart';
import 'package:doan_app_dacdoan/domain/services/voucher_optimizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const filterEngine = RestaurantFilterEngine();
  const priceCalc = PriceCalculator();
  const optimizer = VoucherOptimizer();
  final restaurants = SeedCatalog.restaurants;

  group('RestaurantFilterEngine (Sprint 1 — Discovery & Sorting)', () {
    test('filters by query across restaurant name, district, and menu dishes', () {
      final byDish = filterEngine.apply(
        restaurants: restaurants,
        criteria: const RestaurantFilterCriteria(query: 'phở'),
      );
      expect(byDish, isNotEmpty);
      expect(byDish.any((r) => r.id == 'res_pho_thin'), isTrue);

      final byDistrict = filterEngine.apply(
        restaurants: restaurants,
        criteria: const RestaurantFilterCriteria(query: 'quận 3'),
      );
      expect(byDistrict, isNotEmpty);
      expect(
        byDistrict.every((r) => r.district.toLowerCase().contains('quận 3')),
        isTrue,
      );
    });

    test('combines multiple dietary tags and budget cap accurately', () {
      final results = filterEngine.apply(
        restaurants: restaurants,
        criteria: const RestaurantFilterCriteria(
          requiredTags: {DietaryTag.under50k, DietaryTag.selfPickup},
          maxDishPriceVnd: 50000,
          pickupOnly: true,
        ),
      );
      expect(results, isNotEmpty);
      for (final r in results) {
        expect(r.supportsPickup, isTrue);
        expect(r.lowestDishPriceVnd, lessThanOrEqualTo(50000));
      }
    });

    test('sorts restaurants by upfront all-in delivered price ascending', () {
      final sorted = filterEngine.apply(
        restaurants: restaurants,
        criteria: const RestaurantFilterCriteria(
          sortBy: RestaurantSortOption.allInPriceAsc,
        ),
        isRaining: true,
      );
      expect(sorted.length, restaurants.length);
      for (var i = 0; i < sorted.length - 1; i++) {
        final curr = priceCalc.estimateAllInForDish(
          dishPriceVnd: sorted[i].featuredDish.priceVnd,
          context: PricingContext(
            distanceKm: sorted[i].distanceKm,
            isRaining: true,
          ),
        );
        final next = priceCalc.estimateAllInForDish(
          dishPriceVnd: sorted[i + 1].featuredDish.priceVnd,
          context: PricingContext(
            distanceKm: sorted[i + 1].distanceKm,
            isRaining: true,
          ),
        );
        expect(curr.standardAllInVnd, lessThanOrEqualTo(next.standardAllInVnd));
      }
    });

    test('sorts restaurants by fastest ETA and highest rating', () {
      final byEta = filterEngine.apply(
        restaurants: restaurants,
        criteria: const RestaurantFilterCriteria(
          sortBy: RestaurantSortOption.etaAsc,
        ),
      );
      for (var i = 0; i < byEta.length - 1; i++) {
        expect(
          byEta[i].baseEtaMinutes,
          lessThanOrEqualTo(byEta[i + 1].baseEtaMinutes),
        );
      }

      final byRating = filterEngine.apply(
        restaurants: restaurants,
        criteria: const RestaurantFilterCriteria(
          sortBy: RestaurantSortOption.ratingDesc,
        ),
      );
      for (var i = 0; i < byRating.length - 1; i++) {
        expect(
          byRating[i].rating,
          greaterThanOrEqualTo(byRating[i + 1].rating),
        );
      }
    });
  });

  group('VoucherNudge formatting (Sprint 1 — Cart UX)', () {
    test('formats clear Vietnamese unlock message with formatted VND', () {
      final now = DateTime(2026, 12, 25, 12, 0);
      final result = optimizer.optimize(
        foodSubtotalVnd: 115000,
        shippingAndPriorityFeeVnd: 15000,
        surchargeVnd: 0,
        deliveryMode: DeliveryMode.standard,
        restaurantId: 'res_pho_thin',
        vouchers: SeedCatalog.starterVouchers(now),
        now: now,
      );
      expect(result.nudge, isNotNull);
      final msg = result.nudge!.formatNudgeMessageVi();
      expect(msg, contains('15.000đ'));
      expect(msg, contains('ANNGON35K'));
      expect(msg, contains('giảm thêm'));
    });
  });
}
