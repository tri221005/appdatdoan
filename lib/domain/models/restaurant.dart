enum DietaryTag {
  lowOil('Ít dầu'),
  eatClean('Eat Clean'),
  vegetarian('Chay'),
  under50k('Dưới 50k'),
  fastUnder20m('Giao <20p'),
  selfPickup('Tự lấy');

  const DietaryTag(this.labelVi);
  final String labelVi;
}

class MenuItem {
  const MenuItem({
    required this.id,
    required this.restaurantId,
    required this.name,
    required this.description,
    required this.emoji,
    required this.priceVnd,
    required this.prepMinutes,
    required this.dietaryTags,
    required this.calories,
    this.isSignature = false,
  });

  final String id;
  final String restaurantId;
  final String name;
  final String description;
  final String emoji;
  final int priceVnd;
  final int prepMinutes;
  final Set<DietaryTag> dietaryTags;
  final int calories;
  final bool isSignature;
}

class Restaurant {
  const Restaurant({
    required this.id,
    required this.name,
    required this.category,
    required this.district,
    required this.emoji,
    required this.rating,
    required this.distanceKm,
    required this.reviewCount,
    required this.baseEtaMinutes,
    required this.tags,
    required this.supportsPickup,
    required this.accentColorValue,
    required this.menu,
  });

  final String id;
  final String name;
  final String category;
  final String district;
  final String emoji;
  final double rating;
  final double distanceKm;
  final int reviewCount;
  final int baseEtaMinutes;
  final Set<DietaryTag> tags;
  final bool supportsPickup;
  final int accentColorValue;
  final List<MenuItem> menu;

  MenuItem get featuredDish =>
      menu.firstWhere((item) => item.isSignature, orElse: () => menu.first);

  int get lowestDishPriceVnd =>
      menu.map((item) => item.priceVnd).reduce((a, b) => a < b ? a : b);

  bool matchesTag(DietaryTag tag) => switch (tag) {
    DietaryTag.under50k => menu.any((item) => item.priceVnd <= 50000),
    DietaryTag.fastUnder20m => baseEtaMinutes <= 20,
    DietaryTag.selfPickup => supportsPickup,
    _ => tags.contains(tag) || menu.any((item) => item.dietaryTags.contains(tag)),
  };
}

