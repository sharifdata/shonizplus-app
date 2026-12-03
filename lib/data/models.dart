import '../core/format.dart';

class Product {
  Product(this.json)
      : id = asInt(json['id']),
        name = asStr(json['name']).trim(),
        slug = asStr(json['slug']),
        sku = asStr(json['sku']),
        brand = asStr(json['brand']),
        category = asStr(json['category']),
        price = asInt(json['price']),
        finalPrice = asInt(json['final_price'] ?? json['price']),
        hasDiscount = asBool(json['has_discount']),
        discountPercent = asInt(json['discount_percent']),
        inStock = json['is_in_stock'] == null ? true : asBool(json['is_in_stock']),
        imageUrl = asStr(json['image_url']),
        isFeatured = asBool(json['is_featured']),
        isNew = asBool(json['is_new']),
        isBestseller = asBool(json['is_bestseller']),
        variantId = asIntOrNull(json['variant_id']);

  final Map<String, dynamic> json;
  final int id;
  final String name;
  final String slug;
  final String sku;
  final String brand;
  final String category;
  final int price;
  final int finalPrice;
  final bool hasDiscount;
  final int discountPercent;
  final bool inStock;
  final String imageUrl;
  final bool isFeatured;
  final bool isNew;
  final bool isBestseller;
  final int? variantId;

  late final String searchText = normalizeFa('$name $brand $category $sku');
}

class Variant {
  Variant(Map<String, dynamic> j)
      : id = asInt(j['id']),
        sku = asStr(j['sku']),
        price = asInt(j['price']),
        finalPrice = asInt(j['final_price'] ?? j['price']),
        stock = asInt(j['stock_quantity']),
        hasDiscount = asBool(j['has_discount']),
        discountPercent = asInt(j['discount_percent']),
        discountCapacity = asIntOrNull(j['discount_remaining_capacity']);

  final int id;
  final String sku;
  final int price;
  final int finalPrice;
  final int stock;
  final bool hasDiscount;
  final int discountPercent;
  final int? discountCapacity;
}

class ProductDetail {
  ProductDetail(Map<String, dynamic> j)
      : base = Product(j),
        description = stripHtml(asStr(j['description'])),
        shortDescription = stripHtml(asStr(j['short_description'])),
        variants = asMapList(j['variants']).map(Variant.new).toList(),
        specs = asMapList(j['specifications'])
            .map((s) => (name: asStr(s['name']), value: asStr(s['value'])))
            .where((s) => s.name.isNotEmpty && s.value.isNotEmpty)
            .toList(),
        reviewCount = asInt(asMap(j['review_stats'])['total_reviews']),
        rating = asDouble(asMap(j['review_stats'])['average_rating']);

  final Product base;
  final String description;
  final String shortDescription;
  final List<Variant> variants;
  final List<({String name, String value})> specs;
  final int reviewCount;
  final double rating;
}

class Category {
  Category(Map<String, dynamic> j)
      : id = asInt(j['id']),
        name = asStr(j['name']),
        slug = asStr(j['slug']),
        parentId = asIntOrNull(j['parent']),
        path = asStr(j['category_path']),
        active = j['is_active'] == null ? true : asBool(j['is_active']);

  final int id;
  final String name;
  final String slug;
  final int? parentId;
  final String path;
  final bool active;
}

class Slide {
  Slide(Map<String, dynamic> j)
      : id = asInt(j['id']),
        title = asStr(j['title']),
        imageUrl = asStr(j['image_url']),
        linkUrl = asStr(j['link_url']);

  final int id;
  final String title;
  final String imageUrl;
  final String linkUrl;
}

class Warehouse {
  Warehouse(Map<String, dynamic> j)
      : id = asInt(j['id']),
        code = asStr(j['code']),
        name = asStr(j['name']),
        isDefault = asBool(j['is_default']),
        cities = (j['service_city_names'] is List)
            ? (j['service_city_names'] as List).map((e) => e.toString()).toList()
            : const <String>[];

  final int id;
  final String code;
  final String name;
  final bool isDefault;
  final List<String> cities;
}

class CartLine {
  CartLine(Map<String, dynamic> j)
      : variantId = asInt(j['variant_id']),
        productId = asInt(j['product_id']),
        name = asStr(j['product_name']),
        quantity = asInt(j['quantity']),
        unitPrice = asInt(j['unit_price']),
        salePrice = asInt(j['sale_price']),
        hasDiscount = asBool(j['has_discount']),
        discountPercent = asInt(j['discount_percent']),
        lineTotal = asInt(j['line_total']),
        stock = asInt(j['stock_quantity']),
        imageUrl = asStr(j['image_url']),
        notice = asStr(j['discount_notice']),
        attributes = asMapList(j['attributes'])
            .map((a) => '${asStr(a['name'])}: ${asStr(a['value'])}')
            .toList();

  final int variantId;
  final int productId;
  final String name;
  final int quantity;
  final int unitPrice;
  final int salePrice;
  final bool hasDiscount;
  final int discountPercent;
  final int lineTotal;
  final int stock;
  final String imageUrl;
  final String notice;
  final List<String> attributes;
}

class CartData {
  CartData(this.json)
      : cartKey = json['cart_key']?.toString(),
        lines = asMapList(json['items']).map(CartLine.new).toList(),
        totalQuantity = asInt(json['total_quantity']),
        totalBeforeDiscount = asInt(json['total_before_discount']),
        discount = asInt(json['discount_amount']),
        total = asInt(json['total']),
        coupon = json['coupon']?.toString(),
        couponDiscount = asInt(json['coupon_discount_amount']),
        ladderDiscount = asInt(json['ladder_discount_amount']),
        warning = asStr(json['warning']),
        couponHint = json['coupon_hint'] is Map ? asMap(json['coupon_hint']) : null;

  final Map<String, dynamic> json;
  final String? cartKey;
  final List<CartLine> lines;
  final int totalQuantity;
  final int totalBeforeDiscount;
  final int discount;
  final int total;
  final String? coupon;
  final int couponDiscount;
  final int ladderDiscount;
  final String warning;
  final Map<String, dynamic>? couponHint;

  bool get isEmpty => lines.isEmpty;
  int qtyOf(int variantId) {
    for (final l in lines) {
      if (l.variantId == variantId) return l.quantity;
    }
    return 0;
  }
}

class Address {
  Address(this.json)
      : id = asInt(json['id']),
        name = asStr(json['name']),
        recipient = asStr(json['recipient_name']),
        state = asStr(json['state']),
        city = asStr(json['city']),
        street = asStr(json['street']),
        postalCode = asStr(json['postal_code']),
        phone = asStr(json['phone_number']),
        details = asStr(json['address_details']),
        isDefault = asBool(json['is_default']);

  final Map<String, dynamic> json;
  final int id;
  final String name;
  final String recipient;
  final String state;
  final String city;
  final String street;
  final String postalCode;
  final String phone;
  final String details;
  final bool isDefault;

  String get title => name.isNotEmpty ? name : '$state، $city';
  String get full => [state, city, street, details].where((s) => s.isNotEmpty).join('، ');
}

const orderStatusLabels = {
  'pending': 'در انتظار پرداخت',
  'processing': 'در حال پردازش',
  'packaged': 'بسته‌بندی شد',
  'shipped': 'ارسال شد',
  'delivered': 'تحویل داده شد',
  'cancelled': 'لغو شد',
  'refunded': 'برگشت خورد',
};

class OrderItem {
  OrderItem(Map<String, dynamic> j)
      : productId = asInt(j['product']),
        name = asStr(j['product_name']),
        quantity = asInt(j['quantity']),
        price = asInt(j['price']),
        originalPrice = asInt(j['original_price']);

  final int productId;
  final String name;
  final int quantity;
  final int price;
  final int originalPrice;
}

class Order {
  Order(this.json)
      : id = asInt(json['id']),
        code = asStr(json['code']),
        status = asStr(json['status']),
        isPaid = asBool(json['is_paid']),
        total = asInt(json['total_amount']),
        createdJalali = asStr(json['created_at_jalali']),
        createdAt = asStr(json['created_at']),
        warehouseName = asStr(json['warehouse_name']),
        discount = asInt(json['discount_amount']),
        shippingCost = asInt(json['shipping_cost']),
        deliveryDateJalali = asStr(json['delivery_date_jalali']),
        notes = asStr(json['order_notes']),
        addressText = [
          asStr(json['address_state']),
          asStr(json['address_city']),
          asStr(json['address_street']),
          asStr(json['address_address_details']),
        ].where((s) => s.isNotEmpty).join('، '),
        recipient = asStr(json['address_recipient_name']),
        items = asMapList(json['items']).map(OrderItem.new).toList();

  final Map<String, dynamic> json;
  final int id;
  final String code;
  final String status;
  final bool isPaid;
  final int total;
  final String createdJalali;
  final String createdAt;
  final String warehouseName;
  final int discount;
  final int shippingCost;
  final String deliveryDateJalali;
  final String notes;
  final String addressText;
  final String recipient;
  final List<OrderItem> items;

  String get statusLabel => orderStatusLabels[status] ?? status;
  String get displayCode => code.isNotEmpty ? code : '#$id';
}
