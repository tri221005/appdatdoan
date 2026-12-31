import '../models/restaurant.dart';
import 'price_calculator.dart';

enum RestaurantSortOption {
  recommended('Đề xuất'),
  allInPriceAsc('Giá trọn gói thấp nhất'),
  etaAsc('Giao nhanh nhất'),
  ratingDesc('Đánh giá cao nhất');

  const RestaurantSortOption(this.labelVi);
  final String labelVi;
}

class RestaurantFilterCriteria {
  const RestaurantFilterCriteria({
    this.query = '',
    this.requiredTags = const {},
    this.maxDishPriceVnd,
    this.pickupOnly = false,
    this.sortBy = RestaurantSortOption.recommended,
  });

  final String query;
  final Set<DietaryTag> requiredTags;
  final int? maxDishPriceVnd;
  final bool pickupOnly;
  final RestaurantSortOption sortBy;
}

/// Pure-Dart multi-criteria filtering & transparent all-in sorting engine
/// for the Home discovery feed.
class RestaurantFilterEngine {
  const RestaurantFilterEngine({
    this.priceCalculator = const PriceCalculator(),
  });

  final PriceCalculator priceCalculator;

  List<Restaurant> apply({
    required List<Restaurant> restaurants,
    required RestaurantFilterCriteria criteria,
    bool isRaining = false,
    bool isPeakHour = false,
    double Function(Restaurant restaurant)? distanceResolver,
  }) {
    final normalizedQuery = criteria.query.trim().toLowerCase();

    final filtered = restaurants.where((restaurant) {
      if (criteria.pickupOnly && !restaurant.supportsPickup) {
        return false;
      }
      if (criteria.maxDishPriceVnd != null &&
          restaurant.lowestDishPriceVnd > criteria.maxDishPriceVnd!) {
        return false;
      }
      for (final tag in criteria.requiredTags) {
        if (!restaurant.matchesTag(tag)) {
          return false;
        }
      }
      if (normalizedQuery.isNotEmpty) {
        final inMeta = restaurant.name.toLowerCase().contains(normalizedQuery) ||
            restaurant.category.toLowerCase().contains(normalizedQuery) ||
            restaurant.district.toLowerCase().contains(normalizedQuery);
        final inMenu = restaurant.menu.any(
          (item) =>
              item.name.toLowerCase().contains(normalizedQuery) ||
              item.description.toLowerCase().contains(normalizedQuery),
        );
        if (!inMeta && !inMenu) return false;
      }
      return true;
    }).toList();

    int allInFor(Restaurant r) {
      final km = distanceResolver?.call(r) ?? r.distanceKm;
      final estimate = priceCalculator.estimateAllInForDish(
        dishPriceVnd: r.featuredDish.priceVnd,
        context: PricingContext(
          distanceKm: km,
          isRaining: isRaining,
          isPeakHour: isPeakHour,
        ),
      );
      return criteria.pickupOnly
          ? estimate.pickupAllInVnd
          : estimate.standardAllInVnd;
    }

    switch (criteria.sortBy) {
      case RestaurantSortOption.recommended:
        return filtered;
      case RestaurantSortOption.allInPriceAsc:
        filtered.sort((a, b) {
          final cmp = allInFor(a).compareTo(allInFor(b));
          return cmp != 0 ? cmp : a.baseEtaMinutes.compareTo(b.baseEtaMinutes);
        });
        return filtered;
      case RestaurantSortOption.etaAsc:
        filtered.sort((a, b) {
          final cmp = a.baseEtaMinutes.compareTo(b.baseEtaMinutes);
          return cmp != 0 ? cmp : b.rating.compareTo(a.rating);
        });
        return filtered;
      case RestaurantSortOption.ratingDesc:
        filtered.sort((a, b) {
          final cmp = b.rating.compareTo(a.rating);
          return cmp != 0 ? cmp : b.reviewCount.compareTo(a.reviewCount);
        });
        return filtered;
    }
  }
}
